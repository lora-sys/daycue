import Foundation

public enum TaskStatus: String, Codable, CaseIterable, Sendable, Hashable {
    case pending
    case completed
    case incomplete
    case skipped

    public var displayName: String {
        switch self {
        case .pending: return "未确认"
        case .completed: return "已完成"
        case .incomplete: return "未完成"
        case .skipped: return "跳过"
        }
    }

    public var isConfirmed: Bool {
        self != .pending
    }
}

public struct Task: Codable, Identifiable, Equatable, Sendable, Hashable {
    public var id: UUID
    public var title: String
    public var startMinute: Int
    public var endMinute: Int
    public var status: TaskStatus
    public var confirmedAt: Date?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        startMinute: Int,
        endMinute: Int,
        status: TaskStatus = .pending,
        confirmedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.status = status
        self.confirmedAt = confirmedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var timeRangeText: String {
        "\(TimeText.format(minute: startMinute))–\(TimeText.format(minute: endMinute))"
    }
}

public struct DailyPlan: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var date: String
    public var tasks: [Task]
    public var savedAt: Date

    public init(
        schemaVersion: Int = DailyPlan.currentSchemaVersion,
        date: String,
        tasks: [Task],
        savedAt: Date
    ) {
        self.schemaVersion = schemaVersion
        self.date = date
        self.tasks = tasks
        self.savedAt = savedAt
    }
}

public enum EventKind: String, Codable, Sendable, CaseIterable, Hashable {
    case start
    case prewrap
    case end
    case resume

    public var sortRank: Int {
        switch self {
        case .start: return 0
        case .prewrap: return 1
        case .end: return 2
        case .resume: return 3
        }
    }
}

public enum EventState: String, Codable, Sendable, Hashable {
    case fired
    case suppressed
}

public struct EventRecord: Codable, Equatable, Sendable, Hashable {
    public var key: String
    public var kind: EventKind
    public var taskID: UUID
    public var date: String
    public var anchorMinute: Int
    public var scheduledAt: Date
    public var state: EventState
    public var recordedAt: Date
    public var reason: String?

    public init(
        key: String,
        kind: EventKind,
        taskID: UUID,
        date: String,
        anchorMinute: Int,
        scheduledAt: Date,
        state: EventState,
        recordedAt: Date,
        reason: String? = nil
    ) {
        self.key = key
        self.kind = kind
        self.taskID = taskID
        self.date = date
        self.anchorMinute = anchorMinute
        self.scheduledAt = scheduledAt
        self.state = state
        self.recordedAt = recordedAt
        self.reason = reason
    }
}

public struct EventLogFile: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var date: String
    public var records: [EventRecord]

    public init(schemaVersion: Int = EventLogFile.currentSchemaVersion, date: String, records: [EventRecord]) {
        self.schemaVersion = schemaVersion
        self.date = date
        self.records = records
    }
}

public struct Settings: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var remindersPaused: Bool
    public var notificationPermissionAsked: Bool
    public var soundEnabled: Bool

    public init(
        schemaVersion: Int = Settings.currentSchemaVersion,
        remindersPaused: Bool = false,
        notificationPermissionAsked: Bool = false,
        soundEnabled: Bool = true
    ) {
        self.schemaVersion = schemaVersion
        self.remindersPaused = remindersPaused
        self.notificationPermissionAsked = notificationPermissionAsked
        self.soundEnabled = soundEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case remindersPaused
        case notificationPermissionAsked
        case soundEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Settings.currentSchemaVersion
        remindersPaused = try container.decodeIfPresent(Bool.self, forKey: .remindersPaused) ?? false
        notificationPermissionAsked = try container.decodeIfPresent(Bool.self, forKey: .notificationPermissionAsked) ?? false
        soundEnabled = try container.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
    }
}
