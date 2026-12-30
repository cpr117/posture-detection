import UserNotifications
import SwiftUI
import OSLog

let logger = Logger(subsystem: "xin.xiezhi.posture", category: "monitor")

final class Reminders: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published var status: UNAuthorizationStatus = .notDetermined
    @Published var feedback = ""
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    @MainActor
    func refresh(request: Bool = false) async {
        var settings = await center.notificationSettings()
        if request && settings.authorizationStatus == .notDetermined {
            do { _ = try await center.requestAuthorization(options: [.alert, .sound]) }
            catch { feedback = "无法申请通知权限" }
            settings = await center.notificationSettings()
        }
        status = settings.authorizationStatus
        logger.info("通知授权状态 \(self.status.rawValue)")
    }

    @MainActor
    func send(_ text: String, test: Bool = false) async {
        await refresh(request: test)
        guard status == .authorized || status == .provisional else {
            feedback = "请在系统设置中允许通知"
            return
        }
        let message = UNMutableNotificationContent()
        message.title = test ? "测试通知" : "坐姿提醒"
        message.body = text
        message.sound = .default
        let request = UNNotificationRequest(identifier: test ? "test" : "posture", content: message, trigger: nil)
        do {
            try await center.add(request)
            feedback = test ? "测试通知已提交" : "刚刚已提醒"
            logger.info("通知已提交给系统")
        } catch {
            feedback = "通知发送失败"
            logger.error("通知发送失败 \(error.localizedDescription)")
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void) {
        completion([.banner, .sound])
    }
}
