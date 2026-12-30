import AVFoundation
import CoreImage
import Vision

final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "xin.xiezhi.posture.camera", qos: .userInitiated)
    private lazy var previewContext = CIContext(options: [.cacheIntermediates: false])
    private var previewEnabled = false
    private var watchdog: DispatchSourceTimer?
    private var lastFrame: TimeInterval = 0
    private var lastAttempt: TimeInterval = 0
    private let receive: (Observation?) -> Void

    init(receive: @escaping (Observation?) -> Void) {
        self.receive = receive
    }

    func setPreviewEnabled(_ enabled: Bool) {
        queue.async { self.previewEnabled = enabled }
    }

    func start() {
        queue.async { [self] in
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            self.watchdog = timer
            timer.schedule(deadline: .now(), repeating: 1)
            timer.setEventHandler { [weak self] in self?.checkStream() }
            timer.resume()
        }
    }

    func stop() {
        queue.async { [self] in
            self.watchdog?.cancel()
            self.watchdog = nil
            self.session.stopRunning()
        }
    }

    private func checkStream() {
        let now = ProcessInfo.processInfo.systemUptime
        // 设备拔出、睡眠唤醒及部分驱动静默断流时，都可能收不到错误回调。
        guard now - lastFrame > 4, now - lastAttempt > 5 else { return }
        lastAttempt = now
        if session.isRunning { session.stopRunning() }
        if !session.inputs.isEmpty { receive(nil) }
        session.beginConfiguration()
        session.inputs.forEach { session.removeInput($0) }
        session.outputs.forEach { session.removeOutput($0) }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            receive(nil)
            return
        }
        session.addInput(input)
        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            receive(nil)
            return
        }
        session.addOutput(output)
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        session.commitConfiguration()
        session.startRunning()
        if !session.isRunning { receive(nil) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard watchdog != nil, now - lastFrame >= 0.19,
              let image = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        autoreleasepool {
            do {
                let size = CGSize(width: CVPixelBufferGetWidth(image), height: CVPixelBufferGetHeight(image))
                var pose = try detectPose(VNImageRequestHandler(cvPixelBuffer: image), size: size)
                if previewEnabled {
                    let previewImage = CIImage(cvPixelBuffer: image)
                    pose.image = previewContext.createCGImage(previewImage, from: previewImage.extent)
                }
                lastFrame = now
                receive(pose)
            } catch {
                receive(nil)
            }
        }
    }
}
