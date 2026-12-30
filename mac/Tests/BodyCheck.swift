import Foundation
import Vision

@main
struct BodyCheck {
    static func main() throws {
        var config = Array("config/config.yaml".utf8CString)
        var enabled: Int32 = 0
        precondition(PostureInit(&config, &enabled) > 0)
        let paths = CommandLine.arguments.dropFirst()
        precondition(paths.count == 8)
        let frames = try paths.map { path in
            let url = URL(fileURLWithPath: path)
            let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
            return try detectPose(VNImageRequestHandler(cgImage: image),
                                  size: CGSize(width: image.width, height: image.height))
        }
        let gestures = frames.dropFirst(4).map { $0.frame.hand }
        print("OK、单指、剪刀、握拳识别结果", gestures)
        precondition(gestures == [2, 1, 1, 1])
        let front = frames[0], side = frames[1], group = frames[2], oblique = frames[3]
        precondition(PostureObserve(front.frame).view == 1 && front.points.count >= 3)
        precondition(PostureObserve(side.frame).view == 2 && side.points.count >= 4)
        precondition(PostureObserve(group.frame).state == 9)
        precondition(PostureObserve(oblique.frame).state == 7)
        print("正面、侧面、多人和斜侧面样图通过")
        // 用直立侧面作为参考，检查实际前倾照片能否通过完整判断链路。
        PostureRestore(Calibration(frontPitch: 0, width: 0.24, y: 0.31, sideHead: 0,
                                   sideTorso: 0, sideNeck: 0, hasFront: 1, hasSide: 1))
        precondition(PostureObserve(side.frame).state == 5)
        print("前倾样图通过")
        var raised = side.frame
        raised.hand = frames[4].frame.hand
        let deadline = ProcessInfo.processInfo.systemUptime + 3
        while PostureObserve(raised).state != 10 {
            precondition(ProcessInfo.processInfo.systemUptime < deadline)
            Thread.sleep(forTimeInterval: 0.2)
        }
        precondition(PostureObserve(raised).state == 10)
        var lowered = side.frame
        lowered.hand = 0
        precondition(PostureObserve(lowered).state == 4)
        print("OK 手势触发、等待放手和自动采样通过")
        let start = ProcessInfo.processInfo.systemUptime
        while PostureObserve(lowered).saved == 0 {
            precondition(ProcessInfo.processInfo.systemUptime - start < 6)
            Thread.sleep(forTimeInterval: 0.2)
        }
        let saved = PostureStandard()
        precondition(saved.hasFront == 1 && saved.hasSide == 1)
        precondition(PostureInit(&config, &enabled) > 0)
        precondition(PostureObserve(side.frame).state == 8)
        PostureRestore(saved)
        precondition(PostureObserve(side.frame).state == 1 && PostureObserve(front.frame).state == 1)
        print("保留正面标准、侧面校准和重新加载通过")
    }
}
