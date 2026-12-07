import AutoBillCore
import Foundation
import UserNotifications

/// 本地通知：发送、点击跳转、权限。
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    private static let linkKey = "link"

    private var center: UNUserNotificationCenter { .current() }

    func activate() {
        center.delegate = self
    }

    /// 只有从未询问过时才会弹出系统提示。
    func requestPermissionIfNeeded() async {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    func notify(about record: TransactionRecord, isDuplicate: Bool, delay: TimeInterval = 0) async {
        let content = UNMutableNotificationContent()
        content.title = NotificationManager.title(for: record)
        content.body = isDuplicate ? "这笔已经记过，没有重复添加" : "已存入待补全，点按选择分类"
        content.sound = .default
        if let link = DeepLink.pendingURL(id: record.id) {
            content.userInfo = [NotificationManager.linkKey: link.absoluteString]
        }
        // 没有通知权限时发送会失败，但账目已经保存在「待补全」里。
        let trigger = delay > 0 ? UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false) : nil
        let request = UNNotificationRequest(identifier: record.id.uuidString, content: content, trigger: trigger)
        try? await center.add(request)
    }

    func removeDelivered(id: UUID) {
        center.removeDeliveredNotifications(withIdentifiers: [id.uuidString])
    }

    static func title(for record: TransactionRecord) -> String {
        let amount = "\(record.direction.displayName) ¥\(Money.format(cents: record.amountCents))"
        return record.counterparty.isEmpty ? amount : "\(amount) · \(record.counterparty)"
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let link = response.notification.request.content.userInfo[NotificationManager.linkKey] as? String
        DispatchQueue.main.async {
            if let link, let url = URL(string: link) {
                AppRouter.shared.open(url)
            }
            completionHandler()
        }
    }
}
