import Foundation

public struct PlanLoadOutcome: Equatable, Sendable {
    public var plan: DailyPlan?
    public var warning: String?
    public var isReadOnly: Bool

    public init(plan: DailyPlan?, warning: String? = nil, isReadOnly: Bool = false) {
        self.plan = plan
        self.warning = warning
        self.isReadOnly = isReadOnly
    }
}

public protocol PlanRepository: Sendable {
    func loadPlan(for date: String) throws -> PlanLoadOutcome
    func savePlan(_ plan: DailyPlan) throws
    func updateStatus(date: String, taskID: UUID, status: TaskStatus, at: Date) throws -> DailyPlan
    func listDates() throws -> [String]
}

public protocol EventLogStore: Sendable {
    func records(for date: String) throws -> [EventRecord]
    func append(_ records: [EventRecord], for date: String) throws
}

public protocol SettingsStore: Sendable {
    func loadSettings() -> Settings
    func saveSettings(_ settings: Settings) throws
}

public struct StartPrompt: Equatable, Sendable {
    public let date: String
    public let taskID: UUID
    public let title: String
    public let startMinute: Int
    public let endMinute: Int

    public init(date: String, taskID: UUID, title: String, startMinute: Int, endMinute: Int) {
        self.date = date
        self.taskID = taskID
        self.title = title
        self.startMinute = startMinute
        self.endMinute = endMinute
    }

    public var timeRangeText: String {
        "\(TimeText.format(minute: startMinute))–\(TimeText.format(minute: endMinute))"
    }
}

public struct StatusPrompt: Equatable, Sendable {
    public let date: String
    public let taskID: UUID
    public let title: String
    public let startMinute: Int
    public let endMinute: Int
    public let isPreviousTask: Bool

    public init(
        date: String,
        taskID: UUID,
        title: String,
        startMinute: Int,
        endMinute: Int,
        isPreviousTask: Bool
    ) {
        self.date = date
        self.taskID = taskID
        self.title = title
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.isPreviousTask = isPreviousTask
    }

    public var timeRangeText: String {
        "\(TimeText.format(minute: startMinute))–\(TimeText.format(minute: endMinute))"
    }
}

public struct PrewrapPrompt: Equatable, Sendable {
    public let date: String
    public let taskID: UUID
    public let title: String
    public let startMinute: Int
    public let endMinute: Int
    public let minutesRemaining: Int

    public init(
        date: String,
        taskID: UUID,
        title: String,
        startMinute: Int,
        endMinute: Int,
        minutesRemaining: Int = Timing.prewrapLeadMinutes
    ) {
        self.date = date
        self.taskID = taskID
        self.title = title
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.minutesRemaining = minutesRemaining
    }
}

public struct ResumePrompt: Equatable, Sendable {
    public let date: String
    public let taskID: UUID
    public let title: String
    public let startMinute: Int
    public let endMinute: Int

    public init(date: String, taskID: UUID, title: String, startMinute: Int, endMinute: Int) {
        self.date = date
        self.taskID = taskID
        self.title = title
        self.startMinute = startMinute
        self.endMinute = endMinute
    }

    public var timeRangeText: String {
        "\(TimeText.format(minute: startMinute))–\(TimeText.format(minute: endMinute))"
    }
}

public struct LockedNotificationRequest: Equatable, Sendable {
    public let key: String
    public let kind: EventKind
    public let date: String
    public let taskID: UUID
    public let title: String
    public let startMinute: Int
    public let endMinute: Int
    public let soundEnabled: Bool

    public init(
        key: String,
        kind: EventKind,
        date: String,
        taskID: UUID,
        title: String,
        startMinute: Int,
        endMinute: Int,
        soundEnabled: Bool = true
    ) {
        self.key = key
        self.kind = kind
        self.date = date
        self.taskID = taskID
        self.title = title
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.soundEnabled = soundEnabled
    }
}

@MainActor
public protocol PromptPresenting: AnyObject, Sendable {
    func presentStart(_ prompt: StartPrompt, followedByStatus status: StatusPrompt?)
    func presentPrewrap(_ prompt: PrewrapPrompt)
    func presentStatus(_ prompt: StatusPrompt)
    func presentResumeCard(_ prompt: ResumePrompt)
    func presentLockedNotification(_ request: LockedNotificationRequest)
    func dismissAll()
}
