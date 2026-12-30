import Foundation
import Vision

@main
struct Soak {
    static func main() throws {
        let args = CommandLine.arguments
        let url = URL(fileURLWithPath: args[1])
        let seconds = Int(args[2])!
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        let blank = CGContext(data: nil, width: 640, height: 480, bitsPerComponent: 8,
                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!.makeImage()!
        var enabled: Int32 = 0
        var config = Array("config/config.yaml".utf8CString)
        precondition(PostureInit(&config, &enabled) > 0)
        let start = ProcessInfo.processInfo.systemUptime
        var count = 0
        var saved = 0
        var alerts = 0
        PostureCalibrate()
        repeat {
            try autoreleasepool {
                let vacant = count % 150 >= 125
                let input = vacant ? blank : image
                let pose = try detectPose(size: CGSize(width: input.width, height: input.height)) {
                    VNImageRequestHandler(cgImage: input)
                }
                precondition((pose.frame.width == 0) == vacant, "样图识别结果异常")
                let result = PostureObserve(pose.frame)
                if result.saved != 0 { saved += 1 }
                if result.alert != 0 { alerts += 1 }
                precondition(!vacant || result.state == 0)
            }
            count += 1
            if count % 150 == 0 { print("已处理 \(count) 帧，提醒 \(alerts) 次"); fflush(stdout) }
            Thread.sleep(forTimeInterval: 0.19)
        } while ProcessInfo.processInfo.systemUptime - start < Double(seconds)
        precondition(saved == 1 && alerts == 0)
        print("完成 \(count) 帧，校准 \(saved) 次，误提醒 \(alerts) 次")
    }
}
