import Foundation

public enum Timing {
    public static let fullscreenDuration: TimeInterval = 3.0
    public static let fullscreenFadeIn: TimeInterval = 0.3
    public static let fullscreenFadeOut: TimeInterval = 0.6
    public static let reduceMotionFade: TimeInterval = 0.2
    public static let prewrapLeadMinutes = 5
    public static let prewrapDuration: TimeInterval = 6.0
    public static let statusPromptDuration: TimeInterval = 8.0
    public static let resumeCardDuration: TimeInterval = 6.0
    public static let statusConfirmationDuration: TimeInterval = 1.5
    public static let graceWindow: TimeInterval = 120
    public static let retryDelay: TimeInterval = 5.0
    public static let heartbeatInterval: TimeInterval = 30.0
    public static let savedBannerDuration: TimeInterval = 4.0
    public static let maxTasksPerDay = 64
    public static let maxTitleLength = 120
    public static let prewrapMessageSeconds = 5
}

public enum StoreError: Error, Equatable, Sendable, LocalizedError {
    case alreadyRunning
    case io(String)
    case encoding(String)
    case unsupportedSchema(Int)
    case invalidDate(String)
    case planNotFound(String)
    case taskNotFound
    case readOnly(String)

    public var errorDescription: String? {
        switch self {
        case .alreadyRunning:
            return "DayCue 已在运行。"
        case .io(let detail):
            return "读写数据失败：\(detail)"
        case .encoding(let detail):
            return "数据格式错误：\(detail)"
        case .unsupportedSchema(let version):
            return "数据由更高版本创建（schemaVersion \(version)），当前版本只读。"
        case .invalidDate(let key):
            return "日期格式无效：\(key)"
        case .planNotFound(let date):
            return "没有找到 \(date) 的计划。"
        case .taskNotFound:
            return "没有找到对应任务。"
        case .readOnly(let detail):
            return detail
        }
    }
}
