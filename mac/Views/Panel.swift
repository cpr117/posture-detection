import SwiftUI
import AVFoundation
import UserNotifications

struct Panel: View {
    @ObservedObject var monitor: Monitor
    @State private var preview = false

    private var tint: Color {
        switch monitor.state {
        case .near, .low, .leaning, .slouch, .denied, .invalidConfig: .orange
        case .normal: .teal
        case .releaseHand, .calibrating, .connecting, .needsCalibration: .blue
        default: .secondary
        }
    }

    private var symbol: String {
        switch monitor.state {
        case .denied, .waiting, .reconnecting: "camera.fill"
        case .paused: "pause.fill"
        case .releaseHand: "hand.raised"
        case .calibrating: "scope"
        case .absent: "person.crop.circle.dashed"
        case .normal: "checkmark"
        default: "figure.seated.side"
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            if preview, let feed = monitor.camera {
                Preview(session: feed.session)
                    .overlay { if let pose = monitor.overlay { Keypoints(pose: pose) } }
                    .frame(width: 328, height: 246)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 74, height: 74)
                    .background(tint.opacity(0.12), in: Circle())
            }
            VStack(spacing: 7) {
                Text(monitor.state.title).font(.title.bold())
                Text(monitor.detail).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).frame(height: 36)
                if monitor.state.warning && monitor.notificationsEnabled {
                    ProgressView(value: Double(min(monitor.elapsed, monitor.delay)), total: Double(monitor.delay))
                        .tint(tint)
                    Text("持续 \(monitor.elapsed) 秒 · 满 \(monitor.delay) 秒提醒")
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            if monitor.state == .denied {
                Button("打开相机设置") {
                    openSettings("com.apple.preference.security?Privacy_Camera")
                }.buttonStyle(.borderedProminent)
            } else if monitor.camera != nil || monitor.state == .paused {
                HStack(spacing: 12) {
                    if monitor.camera != nil {
                        Button(monitor.calibrating ? "取消校准" : "坐直并校准") { monitor.calibrate() }
                            .buttonStyle(.borderedProminent)
                            .disabled([.connecting, .reconnecting].contains(monitor.state))
                    }
                    Button(monitor.state == .paused ? "恢复检测" : "暂停检测") { monitor.toggle() }
                }.controlSize(.large)
            } else if monitor.state == .waiting || monitor.state == .connecting {
                ProgressView().controlSize(.small)
            }
            if monitor.camera != nil && !monitor.calibrating {
                Text("在脸旁比出 OK 手势约 1 秒，也能开始校准。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(spacing: 14) {
                Toggle(isOn: $preview) { Label("相机预览", systemImage: "video") }
                    .toggleStyle(.switch).disabled(monitor.camera == nil)
                HStack {
                    Label("坐姿标准", systemImage: "scope")
                    Spacer()
                    Text(monitor.viewName + (monitor.view == 0 ? "" : monitor.calibrated ? " · 已校准" : " · 未校准")).foregroundStyle(.secondary)
                }
                NotificationRow(reminders: monitor.reminders, enabled: monitor.notificationsEnabled)
            }
            Text("画面仅在本机分析，不保存照片或视频。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(24).frame(width: 376)
        .onChange(of: preview) { _, enabled in monitor.preview = enabled }
        .onDisappear { monitor.preview = false }
        .onAppear { monitor.preview = preview }
    }
}

private func openSettings(_ pane: String) {
    if let url = URL(string: "x-apple.systempreferences:" + pane) { NSWorkspace.shared.open(url) }
}

private struct NotificationRow: View {
    @ObservedObject var reminders: Reminders
    let enabled: Bool
    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack {
                Label("系统通知", systemImage: "bell")
                Spacer()
                if !enabled { Text("已关闭").foregroundStyle(.secondary) }
                else if reminders.status == .denied {
                    Button("打开通知设置") { openSettings("com.apple.preference.notifications") }
                } else {
                    Button("测试通知") {
                        Task { await reminders.send("坐姿助手可以发送提醒了。", test: true) }
                    }
                }
            }
            if !reminders.feedback.isEmpty { Text(reminders.feedback).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

private struct Preview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspect
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        (view.layer as? AVCaptureVideoPreviewLayer)?.session = session
    }
}

private struct Keypoints: View {
    let pose: Observation

    var body: some View {
        Canvas { context, size in
            guard pose.size.width > 0, pose.size.height > 0 else { return }
            let scale = min(size.width / pose.size.width, size.height / pose.size.height)
            let dx = (size.width - pose.size.width * scale) / 2
            let dy = (size.height - pose.size.height * scale) / 2
            for p in pose.points {
                let rect = CGRect(x: dx + p.x * scale - 4, y: dy + p.y * scale - 4, width: 8, height: 8)
                let circle = Path(ellipseIn: rect)
                context.fill(circle, with: .color(.mint))
                context.stroke(circle, with: .color(.white), lineWidth: 1.5)
            }
        }.allowsHitTesting(false)
    }
}
