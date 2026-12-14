import Foundation

public struct ScheduledEvent: Equatable, Sendable, Hashable {
    public let key: String
    public let kind: EventKind
    public let taskID: UUID
    public let date: String
    public let anchorMinute: Int
    public let minuteOfDay: Int
    public let scheduledAt: Date

    public init(
        key: String,
        kind: EventKind,
        taskID: UUID,
        date: String,
        anchorMinute: Int,
        minuteOfDay: Int,
        scheduledAt: Date
    ) {
        self.key = key
        self.kind = kind
        self.taskID = taskID
        self.date = date
        self.anchorMinute = anchorMinute
        self.minuteOfDay = minuteOfDay
        self.scheduledAt = scheduledAt
    }
}

public enum EventDerivation {
    public static func eventKey(date: String, taskID: UUID, kind: EventKind, anchorMinute: Int) -> String {
        "\(date)|\(taskID.uuidString)|\(kind.rawValue)|\(anchorMinute)"
    }

    public static func events(for plan: DailyPlan, clock: DayClock) -> [ScheduledEvent] {
        var result: [ScheduledEvent] = []
        for task in plan.tasks {
            if let startDate = clock.date(forMinute: task.startMinute, onDateKey: plan.date) {
                result.append(ScheduledEvent(
                    key: eventKey(date: plan.date, taskID: task.id, kind: .start, anchorMinute: task.startMinute),
                    kind: .start,
                    taskID: task.id,
                    date: plan.date,
                    anchorMinute: task.startMinute,
                    minuteOfDay: task.startMinute,
                    scheduledAt: startDate
                ))
            }
            let duration = task.endMinute - task.startMinute
            if duration > Timing.prewrapLeadMinutes {
                let prewrapMinute = task.endMinute - Timing.prewrapLeadMinutes
                if let prewrapDate = clock.date(forMinute: prewrapMinute, onDateKey: plan.date) {
                    result.append(ScheduledEvent(
                        key: eventKey(date: plan.date, taskID: task.id, kind: .prewrap, anchorMinute: task.endMinute),
                        kind: .prewrap,
                        taskID: task.id,
                        date: plan.date,
                        anchorMinute: task.endMinute,
                        minuteOfDay: prewrapMinute,
                        scheduledAt: prewrapDate
                    ))
                }
            }
            if let endDate = clock.date(forMinute: task.endMinute, onDateKey: plan.date) {
                result.append(ScheduledEvent(
                    key: eventKey(date: plan.date, taskID: task.id, kind: .end, anchorMinute: task.endMinute),
                    kind: .end,
                    taskID: task.id,
                    date: plan.date,
                    anchorMinute: task.endMinute,
                    minuteOfDay: task.endMinute,
                    scheduledAt: endDate
                ))
            }
        }
        result.sort { lhs, rhs in
            if lhs.scheduledAt != rhs.scheduledAt { return lhs.scheduledAt < rhs.scheduledAt }
            if lhs.kind.sortRank != rhs.kind.sortRank { return lhs.kind.sortRank < rhs.kind.sortRank }
            return lhs.taskID.uuidString < rhs.taskID.uuidString
        }
        return result
    }
}
