import CoreImage
import Foundation
import Vision

@main
struct DetectionBenchmark {
    private static let size = CGSize(width: 640, height: 480)
    private static let clock = ContinuousClock()

    private struct Landmark: Equatable {
        let location: CGPoint
        let confidence: Float

        init(_ point: VNRecognizedPoint) {
            location = point.location
            confidence = point.confidence
        }
    }

    private struct RawVisionOutput: Equatable {
        struct Face: Equatable {
            let bounds: CGRect
            let confidence: Float
            let pitch: Double?
            let roll: Double?
            let yaw: Double?
        }

        struct Body: Equatable {
            let confidence: Float
            let points: [VNHumanBodyPoseObservation.JointName: Landmark]
        }

        struct Hand: Equatable {
            let confidence: Float
            let chirality: Int
            let points: [VNHumanHandPoseObservation.JointName: Landmark]
        }

        let faces: [Face]
        let bodies: [Body]
        let hands: [Hand]

        init(_ requests: PoseRequests) throws {
            faces = (requests.faces.results ?? []).map {
                Face(bounds: $0.boundingBox, confidence: $0.confidence, pitch: $0.pitch?.doubleValue,
                     roll: $0.roll?.doubleValue, yaw: $0.yaw?.doubleValue)
            }
            bodies = try (requests.bodies.results ?? []).map {
                Body(confidence: $0.confidence, points: try $0.recognizedPoints(.all).mapValues(Landmark.init))
            }
            hands = try (requests.hands.results ?? []).map {
                Hand(confidence: $0.confidence, chirality: $0.chirality.rawValue,
                     points: try $0.recognizedPoints(.all).mapValues(Landmark.init))
            }
        }
    }

    private struct Output: Equatable {
        let geometry: [Double]
        let flags: [Int32]
        let points: [CGPoint]

        init(_ pose: Observation, _ result: PostureResult) {
            let frame = pose.frame
            geometry = [frame.span, frame.width, frame.y, frame.pitch] +
                [frame.nose, frame.ear, frame.shoulder, frame.hip].flatMap { [$0.x, $0.y] }
            flags = [frame.frontal, frame.multiple, frame.hand,
                     result.state, result.view, result.alert, result.saved]
            points = pose.points
        }
    }

    private struct Measurement {
        let outputs: [Output]
        let median: Double
        let p90: Double
        let cpuPerFrame: Double
    }

    static func main() throws {
        try DispatchQueue(label: "fan.u1.sitright.benchmark", qos: .userInitiated).sync {
            try run(paths: CommandLine.arguments.dropFirst())
        }
    }

    private static func run(paths: ArraySlice<String>) throws {
        let format = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        let context = CIContext(options: [.cacheIntermediates: false])
        let bounds = CGRect(origin: .zero, size: size)
        let photographs = try paths.map { path in
            guard let image = CIImage(contentsOf: URL(fileURLWithPath: path)) else {
                throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: path])
            }
            return image
        }
        precondition(!photographs.isEmpty)
        let frames = (photographs.map(Optional.some) + [nil]).map { photograph in
            var buffer: CVPixelBuffer?
            precondition(CVPixelBufferCreate(nil, Int(size.width), Int(size.height), format,
                                             [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &buffer) == 0)
            let background = CIImage(color: .black).cropped(to: bounds)
            let image = photograph.map { image in
                let scale = min(size.width / image.extent.width, size.height / image.extent.height)
                let transform = CGAffineTransform(translationX: bounds.midX - image.extent.midX * scale,
                                                  y: bounds.midY - image.extent.midY * scale)
                    .scaledBy(x: scale, y: scale)
                return image.transformed(by: transform).composited(over: background)
            } ?? background
            context.render(image, to: buffer!, bounds: bounds, colorSpace: nil)
            return buffer!
        }
        var config = Array("config/config.yaml".utf8CString)
        var enabled: Int32 = 0
        precondition(PostureInit(&config, &enabled) > 0)

        try checkRawVision(frames)

        for preview in [false, true] {
            let baseline = try measure(frames, rounds: 2, parallel: false, preview: preview, context: context)
            let warm = try measure(frames, rounds: 2, parallel: true, preview: preview, context: context)
            check(warm.outputs, against: baseline.outputs)
            precondition(baseline.outputs.contains { !$0.points.isEmpty })
            precondition(baseline.outputs[frames.count - 1].flags[0...3].allSatisfy { $0 == 0 })

            var serial: [Measurement] = [], parallel: [Measurement] = []
            for round in 0..<6 {
                for concurrent in [round.isMultiple(of: 2), !round.isMultiple(of: 2)] {
                    let run = try measure(frames, rounds: 12, parallel: concurrent, preview: preview, context: context)
                    check(run.outputs, against: baseline.outputs)
                    if concurrent { parallel.append(run) } else { serial.append(run) }
                }
            }
            let count = serial.reduce(0) { $0 + $1.outputs.count }
            print("预览\(preview ? "开启" : "关闭")，每组 \(serial.count) 轮、\(count) 帧，结果一致")
            report("顺序", serial)
            report("并行", parallel)
            fflush(stdout)
        }
    }

    private static func checkRawVision(_ frames: [CVPixelBuffer]) throws {
        for (index, pixels) in frames.enumerated() {
            try autoreleasepool {
                let serial = PoseRequests()
                let parallel = PoseRequests()
                let makeHandler = { VNImageRequestHandler(cvPixelBuffer: pixels) }
                try makeHandler().perform(serial.all)
                try parallel.performConcurrently(makeHandler: makeHandler)
                let expected = try RawVisionOutput(serial)
                let actual = try RawVisionOutput(parallel)
                precondition(actual.faces == expected.faces, "样图 \(index + 1) 的人脸观测不同")
                precondition(actual.bodies == expected.bodies, "样图 \(index + 1) 的人体观测不同")
                precondition(actual.hands == expected.hands, "样图 \(index + 1) 的手势观测不同")
            }
        }
        print("共 \(frames.count) 帧，原始 Vision 观测一致")
    }

    private static func measure(_ frames: [CVPixelBuffer], rounds: Int, parallel: Bool,
                                preview: Bool, context: CIContext) throws -> Measurement {
        PostureReset()
        let count = frames.count * rounds
        var outputs: [Output] = [], durations: [Double] = []
        outputs.reserveCapacity(count)
        durations.reserveCapacity(count)
        let cpuStart = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        for _ in 0..<rounds {
            for pixels in frames {
                try autoreleasepool {
                    let start = clock.now
                    let makeHandler = { VNImageRequestHandler(cvPixelBuffer: pixels) }
                    let pose: Observation
                    if parallel {
                        pose = try detectPose(size: size, makeHandler: makeHandler)
                    } else {
                        let requests = PoseRequests()
                        try makeHandler().perform(requests.all)
                        pose = try requests.observation(size: size)
                    }
                    if preview {
                        let image = CIImage(cvPixelBuffer: pixels)
                        precondition(context.createCGImage(image, from: image.extent)?.width == Int(size.width))
                    }
                    let result = PostureObserve(pose.frame)
                    let duration = start.duration(to: clock.now).components
                    durations.append(Double(duration.seconds) * 1e3 + Double(duration.attoseconds) / 1e15)
                    outputs.append(Output(pose, result))
                }
            }
        }
        let cpu = Double(clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - cpuStart) / (1e6 * Double(count))
        durations.sort()
        return Measurement(outputs: outputs, median: durations[count / 2], p90: durations[count * 9 / 10],
                           cpuPerFrame: cpu)
    }

    private static func check(_ actual: [Output], against expected: [Output]) {
        for (index, value) in actual.enumerated() {
            precondition(value == expected[index % expected.count], "样图 \(index % expected.count + 1) 的关键点或判断结果不同")
        }
    }

    private static func report(_ label: String, _ runs: [Measurement]) {
        let medians = runs.map(\.median).sorted()
        let tails = runs.map(\.p90).sorted()
        let cpu = runs.map(\.cpuPerFrame).sorted()
        func median(_ sorted: [Double]) -> Double {
            (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
        }
        print(String(format: "%@ 中位数 %.2f ms/帧（各轮 %.2f–%.2f），P90 %.2f ms/帧，CPU %.2f ms/帧",
                     label, median(medians), medians.first!, medians.last!, median(tails), median(cpu)))
    }
}
