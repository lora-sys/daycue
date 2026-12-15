import DayCueDomain
import Foundation
import UserNotifications

enum NotificationAction: Sendable {
    case openMainWindow
    case setStatus(date: String, taskID: UUID, status: TaskStatus)
}

struct NotificationPermissionState: Sendable {
    let authorized: Bool
    let denied: Bool
    let canRequest: Bool
    let text: String
}

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let statusCategory = "DAYCUE_STATUS"
    static let infoCategory = "DAYCUE_INFO"
    static let completeAction = "DAYCUE_MARK_COMPLETED"
    static let incompleteAction = "DAYCUE_MARK_INCOMPLETE"
    static let skippedAction = "DAYCUE_MARK_SKIPPED"

    private let available: Bool
    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }
    private var onAction: (@MainActor @Sendable (NotificationAction) -> Void)?

    override init() {
        available = Bundle.main.bundleIdentifier != nil
        super.init()
        guard available else { return }
        center.delegate = self
        registerCategories()
    }

    @MainActor
    func setActionHandler(_ handler: @escaping @MainActor @Sendable (NotificationAction) -> Void) {
        onAction = handler
    }

    private func registerCategories() {
        let complete = UNNotificationAction(identifier: Self.completeAction, title: "已完成", options: [])
        let incomplete = UNNotificationAction(identifier: Self.incompleteAction, title: "未完成", options: [])
        let skipped = UNNotificationAction(identifier: Self.skippedAction, title: "跳过", options: [])
        let status = UNNotificationCategory(
            identifier: Self.statusCategory,
            actions: [complete, incomplete, skipped],
            intentIdentifiers: [],
            options: []
        )
        let info = UNNotificationCategory(
            identifier: Self.infoCategory,
            actions: [],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([status, info])
    }

    func state() async -> NotificationPermissionState {
        guard available else {
            return NotificationPermissionState(authorized: false, denied: false, canRequest: false, text: "仅在 App 包中可用")
        }
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return NotificationPermissionState(authorized: true, denied: false, canRequest: false, text: "已允许")
        case .denied:
            return NotificationPermissionState(authorized: false, denied: true, canRequest: false, text: "已拒绝")
        case .notDetermined:
            return NotificationPermissionState(authorized: false, denied: false, canRequest: true, text: "尚未询问")
        @unknown default:
            return NotificationPermissionState(authorized: false, denied: false, canRequest: false, text: "未知")
        }
    }

    func isAuthorized() async -> Bool {
        await state().authorized
    }

    func requestAuthorization() async -> NotificationPermissionState {
        guard available else { return await state() }
        _ = try? await center.requestAuthorization(options: [.alert])
        return await state()
    }

    func postLockedNotification(_ request: LockedNotificationRequest) {
        guard available else { return }
        let content = UNMutableNotificationContent()
        if request.kind == .prewrap {
            content.title = "「\(request.title)」还有 \(Timing.prewrapLeadMinutes) 分钟结束"
            content.body = "准备收尾。"
            content.categoryIdentifier = Self.infoCategory
        } else {
            content.title = "「\(request.title)」已到结束时间"
            content.body = "点击选择任务状态，或打开 DayCue 查看。"
            content.categoryIdentifier = Self.statusCategory
        }
        content.sound = request.soundEnabled ? .default : nil
        content.userInfo = [
            "date": request.date,
            "taskID": request.taskID.uuidString,
            "kind": request.kind.rawValue,
            "key": request.key,
        ]
        content.threadIdentifier = request.date
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let item = UNNotificationRequest(identifier: request.key, content: content, trigger: trigger)
        center.add(item) { error in
            if let error {
                AppLog.write("notification add failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let action: NotificationAction?
        let info = response.notification.request.content.userInfo
        let date = info["date"] as? String
        let taskIDString = info["taskID"] as? String

        switch response.actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            action = .openMainWindow
        case Self.completeAction:
            action = Self.statusAction(.completed, date: date, taskIDString: taskIDString)
        case Self.incompleteAction:
            action = Self.statusAction(.incomplete, date: date, taskIDString: taskIDString)
        case Self.skippedAction:
            action = Self.statusAction(.skipped, date: date, taskIDString: taskIDString)
        default:
            action = nil
        }

        guard let action else { return }
        await MainActor.run {
            self.onAction?(action)
        }
    }

    private static func statusAction(_ status: TaskStatus, date: String?, taskIDString: String?) -> NotificationAction? {
        guard let date, let taskIDString, let taskID = UUID(uuidString: taskIDString) else {
            return nil
        }
        return .setStatus(date: date, taskID: taskID, status: status)
    }
}
