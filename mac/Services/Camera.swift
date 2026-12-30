import AVFoundation
import CoreImage
import Vision

final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "fan.u1.sitright.camera", qos: .userInitiated)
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
#if CAMERA_BENCHMARK
        let callback = LiveCameraTiming.now()
#endif
        let now = ProcessInfo.processInfo.systemUptime
        let selected = watchdog != nil && now - lastFrame >= 0.19
        let image = selected ? CMSampleBufferGetImageBuffer(sampleBuffer) : nil
#if CAMERA_BENCHMARK
        let round = LiveCameraTiming.shared.delivered(at: callback, selected: selected, validBuffer: image != nil)
#endif
        guard let image else { return }
        autoreleasepool {
            do {
                let size = CGSize(width: CVPixelBufferGetWidth(image), height: CVPixelBufferGetHeight(image))
#if CAMERA_BENCHMARK
                let captured = session.synchronizationClock.map {
                    CMSyncConvertTime(sampleBuffer.presentationTimeStamp, from: $0, to: CMClockGetHostTimeClock()).seconds
                }.flatMap { $0.isFinite && $0 <= callback ? $0 : nil }
                let visionStart = LiveCameraTiming.now()
#endif
                var pose = try detectPose(size: size) { VNImageRequestHandler(cvPixelBuffer: image) }
#if CAMERA_BENCHMARK
                let visionEnd = LiveCameraTiming.now()
#endif
                if previewEnabled {
                    let previewImage = CIImage(cvPixelBuffer: image)
                    pose.image = previewContext.createCGImage(previewImage, from: previewImage.extent)
                }
#if CAMERA_BENCHMARK
                let conversion = previewEnabled ? LiveCameraTiming.now() - visionEnd : nil
                if let round {
                    var timing = LiveFrameTiming(round: round, captured: captured, callback: callback)
                    LiveCameraTiming.shared.processed(timing, vision: visionEnd - visionStart, conversion: conversion,
                                                      previewFailed: previewEnabled && pose.image == nil,
                                                      hasObservation: pose.frame.width > 0 || !pose.points.isEmpty ||
                                                          pose.frame.hand != 0 || pose.frame.multiple != 0,
                                                      width: Int(size.width), height: Int(size.height),
                                                      format: CVPixelBufferGetPixelFormatType(image))
                    timing.dispatched = LiveCameraTiming.now()
                    pose.timing = timing
                }
#endif
                lastFrame = now
                receive(pose)
            } catch {
#if CAMERA_BENCHMARK
                if let round { LiveCameraTiming.shared.failed(round) }
#endif
                receive(nil)
            }
        }
    }

#if CAMERA_BENCHMARK
    func captureOutput(_ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        LiveCameraTiming.shared.dropped()
    }
#endif
}
