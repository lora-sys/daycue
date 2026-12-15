import DayCueDomain
import Foundation

public enum ReconcileReason: String, Sendable {
    case launch
    case wake
    case unlock
    case timer
    case planSaved
    case clockChange
    case dayChange
    case pauseChanged
    case heartbeat
    case notificationAction
    case statusChanged
    case manual

    var allowsResumeCard: Bool {
        switch self {
        case .launch, .wake, .unlock:
            return true
        default:
            return false
        }
    }
}

public enum SchedulerAction: Equatable, Sendable {
    case start(StartPrompt, followedBy: StatusPrompt?)
    case prewrap(PrewrapPrompt)
    case status(StatusPrompt)
    case resume(ResumePrompt)
    case lockedNotification(LockedNotificationRequest)
}

public struct ReconcileOutput: Equatable, Sendable {
    public var records: [EventRecord]
    public var actions: [SchedulerAction]
    public var nextFireDate: Date?
    public var nextMidnight: Date?

    public init(
        records: [EventRecord] = [],
        actions: [SchedulerAction] = [],
        nextFireDate: Date? = nil,
        nextMidnight: Date? = nil
    ) {
        self.records = records
        self.actions = actions
        self.nextFireDate = nextFireDate
        self.nextMidnight = nextMidnight
    }
}

public struct ReconcileInput: Sendable {
    public let now: Date
    public let reason: ReconcileReason
    public let plan: DailyPlan?
    public let recorded: [EventRecord]
    public let settings: Settings
    public let isLocked: Bool
    public let notificationAuthorized: Bool
    public let clock: DayClock

    public init(
        now: Date,
        reason: ReconcileReason,
        plan: DailyPlan?,
        recorded: [EventRecord],
        settings: Settings,
        isLocked: Bool,
        notificationAuthorized: Bool,
        clock: DayClock
    ) {
        self.now = now
        self.reason = reason
        self.plan = plan
        self.recorded = recorded
        self.settings = settings
        self.isLocked = isLocked
        self.notificationAuthorized = notificationAuthorized
        self.clock = clock
    }
}

public enum SchedulerEngine {
    public static func reconcile(_ input: ReconcileInput) -> ReconcileOutput {
        let clock = input.clock
        let todayKey = clock.dateKey(for: input.now)
        let nextMidnight = clock.nextMidnight(after: input.now)
        var output = ReconcileOutput(nextMidnight: nextMidnight)

        guard let plan = input.plan, plan.date == todayKey else {
            return output
        }

        let events = EventDerivation.events(for: plan, clock: clock)
        let tasksByID = Dictionary(plan.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var recordsByKey: [String: EventRecord] = [:]
        for record in input.recorded where record.date == todayKey {
            if recordsByKey[record.key] == nil {
                recordsByKey[record.key] = record
            }
        }
        var recordedKeys = Set(recordsByKey.keys)
        let unrecorded = events.filter { !recordedKeys.contains($0.key) }
        let due = unrecorded.filter { $0.scheduledAt <= input.now }.sorted(by: eventOrder)
        let future = unrecorded.filter { $0.scheduledAt > input.now }.sorted(by: eventOrder)

        func makeRecord(_ event: ScheduledEvent, state: EventState, reason: String?) -> EventRecord {
            EventRecord(
                key: event.key,
                kind: event.kind,
                taskID: event.taskID,
                date: event.date,
                anchorMinute: event.anchorMinute,
                scheduledAt: event.scheduledAt,
                state: state,
                recordedAt: input.now,
                reason: reason
            )
        }

        func commit(_ record: EventRecord) {
            output.records.append(record)
            recordsByKey[record.key] = record
            recordedKeys.insert(record.key)
        }

        if input.settings.remindersPaused {
            for event in due {
                commit(makeRecord(event, state: .suppressed, reason: "paused"))
            }
            output.nextFireDate = future.first?.scheduledAt
            return output
        }

        if input.isLocked {
            for event in due {
                let lateness = input.now.timeIntervalSince(event.scheduledAt)
                guard lateness <= Timing.graceWindow else {
                    commit(makeRecord(event, state: .suppressed, reason: "stale"))
                    continue
                }
                switch event.kind {
                case .start:
                    commit(makeRecord(event, state: .suppressed, reason: "locked"))
                case .prewrap, .end:
                    if input.notificationAuthorized {
                        commit(makeRecord(event, state: .fired, reason: nil))
                        if let task = tasksByID[event.taskID], task.status == .pending {
                            output.actions.append(.lockedNotification(LockedNotificationRequest(
                                key: event.key,
                                kind: event.kind,
                                date: plan.date,
                                taskID: task.id,
                                title: task.title,
                                startMinute: task.startMinute,
                                endMinute: task.endMinute,
                                soundEnabled: input.settings.soundEnabled
                            )))
                        }
                    } else {
                        commit(makeRecord(event, state: .suppressed, reason: "locked"))
                    }
                case .resume:
                    break
                }
            }
            output.nextFireDate = future.first?.scheduledAt
            return output
        }

        var withinGrace: [ScheduledEvent] = []
        for event in due {
            let lateness = input.now.timeIntervalSince(event.scheduledAt)
            if lateness <= Timing.graceWindow {
                withinGrace.append(event)
            } else {
                commit(makeRecord(event, state: .suppressed, reason: "stale"))
            }
        }

        let grouped = Dictionary(grouping: withinGrace) { event in
            Int((event.scheduledAt.timeIntervalSince1970 / 60).rounded())
        }
        for minuteStamp in grouped.keys.sorted() {
            guard let group = grouped[minuteStamp]?.sorted(by: eventOrder) else { continue }
            for event in group {
                commit(makeRecord(event, state: .fired, reason: nil))
            }
            emitActions(
                for: group,
                plan: plan,
                tasksByID: tasksByID,
                into: &output.actions
            )
        }

        if input.reason.allowsResumeCard {
            let currentMinute = clock.minuteOfDay(for: input.now)
            if let task = plan.tasks.first(where: {
                $0.status == .pending && $0.startMinute <= currentMinute && currentMinute < $0.endMinute
            }) {
                let startKey = EventDerivation.eventKey(
                    date: plan.date,
                    taskID: task.id,
                    kind: .start,
                    anchorMinute: task.startMinute
                )
                let resumeKey = EventDerivation.eventKey(
                    date: plan.date,
                    taskID: task.id,
                    kind: .resume,
                    anchorMinute: task.startMinute
                )
                let startWasSuppressed = recordsByKey[startKey].map { record in
                    record.state == .suppressed && (record.reason == "stale" || record.reason == "locked")
                } ?? false
                if startWasSuppressed && !recordedKeys.contains(resumeKey) {
                    let resumeRecord = EventRecord(
                        key: resumeKey,
                        kind: .resume,
                        taskID: task.id,
                        date: plan.date,
                        anchorMinute: task.startMinute,
                        scheduledAt: input.now,
                        state: .fired,
                        recordedAt: input.now,
                        reason: nil
                    )
                    commit(resumeRecord)
                    output.actions.append(.resume(ResumePrompt(
                        date: plan.date,
                        taskID: task.id,
                        title: task.title,
                        startMinute: task.startMinute,
                        endMinute: task.endMinute
                    )))
                }
            }
        }

        output.nextFireDate = events.first { event in
            !recordedKeys.contains(event.key) && event.scheduledAt > input.now
        }?.scheduledAt
        return output
    }

    private static func eventOrder(_ lhs: ScheduledEvent, _ rhs: ScheduledEvent) -> Bool {
        if lhs.scheduledAt != rhs.scheduledAt { return lhs.scheduledAt < rhs.scheduledAt }
        if lhs.kind.sortRank != rhs.kind.sortRank { return lhs.kind.sortRank < rhs.kind.sortRank }
        return lhs.taskID.uuidString < rhs.taskID.uuidString
    }

    private static func emitActions(
        for group: [ScheduledEvent],
        plan: DailyPlan,
        tasksByID: [UUID: Task],
        into actions: inout [SchedulerAction]
    ) {
        let starts = group.filter { $0.kind == .start }
        let ends = group.filter { $0.kind == .end }
        let prewraps = group.filter { $0.kind == .prewrap }

        for prewrap in prewraps {
            guard let task = tasksByID[prewrap.taskID], task.status == .pending else { continue }
            actions.append(.prewrap(PrewrapPrompt(
                date: plan.date,
                taskID: task.id,
                title: task.title,
                startMinute: task.startMinute,
                endMinute: task.endMinute
            )))
        }

        if let startEvent = starts.first, let startTask = tasksByID[startEvent.taskID] {
            let startPrompt = StartPrompt(
                date: plan.date,
                taskID: startTask.id,
                title: startTask.title,
                startMinute: startTask.startMinute,
                endMinute: startTask.endMinute
            )
            var followedStatus: StatusPrompt?
            for endEvent in ends {
                guard let endedTask = tasksByID[endEvent.taskID], endedTask.status == .pending else { continue }
                let status = StatusPrompt(
                    date: plan.date,
                    taskID: endedTask.id,
                    title: endedTask.title,
                    startMinute: endedTask.startMinute,
                    endMinute: endedTask.endMinute,
                    isPreviousTask: true
                )
                if followedStatus == nil {
                    followedStatus = status
                } else {
                    actions.append(.status(status))
                }
            }
            actions.append(.start(startPrompt, followedBy: followedStatus))
            return
        }

        for endEvent in ends {
            guard let endedTask = tasksByID[endEvent.taskID], endedTask.status == .pending else { continue }
            actions.append(.status(StatusPrompt(
                date: plan.date,
                taskID: endedTask.id,
                title: endedTask.title,
                startMinute: endedTask.startMinute,
                endMinute: endedTask.endMinute,
                isPreviousTask: false
            )))
        }
    }
}
