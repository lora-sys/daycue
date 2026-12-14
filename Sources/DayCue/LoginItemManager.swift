import Foundation
import ServiceManagement

struct LoginItemStatus: Sendable {
    let isOn: Bool
    let text: String
}

enum LoginItemManager {
    static func current() -> LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled:
            return LoginItemStatus(isOn: true, text: "已开启，登录后自动在后台运行")
        case .notRegistered:
            return LoginItemStatus(isOn: false, text: "未开启")
        case .requiresApproval:
            return LoginItemStatus(isOn: false, text: "等待在「系统设置 › 通用 › 登录项」中允许")
        case .notFound:
            return LoginItemStatus(isOn: false, text: "仅在安装后的 App 中可用")
        @unknown default:
            return LoginItemStatus(isOn: false, text: "状态未知")
        }
    }

    static func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        if enabled {
            try service.register()
        } else {
            try service.unregister()
        }
    }
}
