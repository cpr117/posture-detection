import SwiftUI

@main
struct PostureApp: App {
    @StateObject private var monitor = Monitor()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("坐姿助手", id: "main") {
            Panel(monitor: monitor)
                .onAppear { monitor.start() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    monitor.becameActive()
                }
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            Text(monitor.state.title)
            ShowPanel()
            if monitor.camera != nil || monitor.state == .paused {
                Button(monitor.state == .paused ? "恢复检测" : "暂停检测") { monitor.toggle() }
            }
            Divider()
            Button("退出坐姿助手") { NSApp.terminate(nil) }.keyboardShortcut("q")
        } label: {
            Image(systemName: monitor.state == .paused ? "pause.circle" : "figure.seated.side")
                .accessibilityLabel("坐姿助手")
        }
    }
}

private struct ShowPanel: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("显示坐姿助手") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
