import DayCueDomain
import DayCueScheduler
import DayCueStore
import Foundation
import Testing

private let testTimeZone = TimeZone(identifier: "Asia/Shanghai")!

private func testCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = testTimeZone
    return calendar
}

private func testClock() -> DayClock {
    DayClock(calendar: testCalendar())
}

private func at(_ key: String, _ hour: Int, _ minute: Int, second: Int = 0) -> Date {
    let base = testClock().date(forMinute: hour * 60 + minute, onDateKey: key)!
    return base.addingTimeInterval(TimeInterval(second))
}

private func makeTask(
    _ title: String,
    _ startMinute: Int,
    _ endMinute: Int,
    status: TaskStatus = .pending
) -> Task {
    Task(
        id: UUID(),
        title: title,
        startMinute: startMinute,
        endMinute: endMinute,
        status: status,
        confirmedAt: status.isConfirmed ? at("2026-12-14", 8, 0) : nil,
        createdAt: at("2026-12-14", 7, 0),
        updatedAt: at("2026-12-14", 7, 0)
    )
}

private func makePlan(_ date: String, _ tasks: [Task]) -> DailyPlan {
    DailyPlan(date: date, tasks: tasks, savedAt: at(date, 7, 0))
}

private func firedRecord(_ task: Task, _ kind: EventKind, date: String = "2026-12-14") -> EventRecord {
    let anchor = kind == .start ? task.startMinute : task.endMinute
    let minute: Int
    switch kind {
    case .start: minute = task.startMinute
    case .prewrap: minute = task.endMinute - Timing.prewrapLeadMinutes
    case .end: minute = task.endMinute
    case .resume: minute = task.startMinute
    }
    let scheduledAt = testClock().date(forMinute: minute, onDateKey: date) ?? at(date, 0, 0)
    return EventRecord(
        key: EventDerivation.eventKey(date: date, taskID: task.id, kind: kind, anchorMinute: anchor),
        kind: kind,
        taskID: task.id,
        date: date,
        anchorMinute: anchor,
        scheduledAt: scheduledAt,
        state: .fired,
        recordedAt: scheduledAt
    )
}

private func makeInput(
    now: Date,
    reason: ReconcileReason = .timer,
    plan: DailyPlan?,
    recorded: [EventRecord] = [],
    paused: Bool = false,
    locked: Bool = false,
    authorized: Bool = false,
    soundEnabled: Bool = true
) -> ReconcileInput {
    ReconcileInput(
        now: now,
        reason: reason,
        plan: plan,
        recorded: recorded,
        settings: Settings(remindersPaused: paused, soundEnabled: soundEnabled),
        isLocked: locked,
        notificationAuthorized: authorized,
        clock: testClock()
    )
}

private let day = "2026-12-14"

@Suite("SchedulerEngine")
struct SchedulerEngineTests {
    @Test("fires start, prewrap, and end in order without duplicates")
    func sequencesStartPrewrapEnd() throws {
        let task = makeTask("写周报", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])

        let start = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 0), plan: plan))
        #expect(start.actions == [.start(
            StartPrompt(date: day, taskID: task.id, title: task.title, startMinute: 540, endMinute: 600),
            followedBy: nil
        )])
        #expect(start.records.count == 1)
        #expect(start.records.first?.kind == .start)
        #expect(start.records.first?.state == .fired)
        #expect(start.nextFireDate == at(day, 9, 55))

        let afterStart = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 1), plan: plan, recorded: start.records))
        #expect(afterStart.records.isEmpty)
        #expect(afterStart.actions.isEmpty)

        let prewrap = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 55, second: 30), plan: plan, recorded: start.records))
        #expect(prewrap.actions == [.prewrap(
            PrewrapPrompt(date: day, taskID: task.id, title: task.title, startMinute: 540, endMinute: 600)
        )])
        #expect(prewrap.records.first?.state == .fired)
        #expect(prewrap.records.first?.kind == .prewrap)
        #expect(prewrap.nextFireDate == at(day, 10, 0))

        let end = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0, second: 20),
            plan: plan,
            recorded: start.records + prewrap.records
        ))
        #expect(end.actions == [.status(
            StatusPrompt(date: day, taskID: task.id, title: task.title, startMinute: 540, endMinute: 600, isPreviousTask: false)
        )])
        #expect(end.records.first?.state == .fired)
        #expect(end.records.first?.kind == .end)
        #expect(end.nextFireDate == nil)

        let repeatRun = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0, second: 40),
            plan: plan,
            recorded: start.records + prewrap.records + end.records
        ))
        #expect(repeatRun.records.isEmpty)
        #expect(repeatRun.actions.isEmpty)
        #expect(plan.tasks.first?.status == .pending)
    }

    @Test("omits prewrap for tasks of five minutes or fewer")
    func skipsPrewrapForShortTask() {
        let task = makeTask("站会", 10 * 60, 10 * 60 + 5)
        let plan = makePlan(day, [task])
        let events = EventDerivation.events(for: plan, clock: testClock())
        #expect(events.map(\.kind) == [.start, .end])

        let result = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 2),
            plan: plan,
            recorded: [firedRecord(task, .start)]
        ))
        #expect(result.records.isEmpty)
        #expect(result.actions.isEmpty)
        #expect(result.nextFireDate == at(day, 10, 5))
    }

    @Test("prewarps a six minute task one minute before its end")
    func prewarpsSixMinuteTask() {
        let task = makeTask("拉伸", 10 * 60, 10 * 60 + 6)
        let plan = makePlan(day, [task])
        let start = SchedulerEngine.reconcile(makeInput(now: at(day, 10, 0), plan: plan))
        #expect(start.records.first?.kind == .start)
        #expect(start.nextFireDate == at(day, 10, 1))

        let prewrap = SchedulerEngine.reconcile(makeInput(now: at(day, 10, 1), plan: plan, recorded: start.records))
        #expect(prewrap.actions == [.prewrap(
            PrewrapPrompt(date: day, taskID: task.id, title: task.title, startMinute: 600, endMinute: 606)
        )])
        #expect(prewrap.nextFireDate == at(day, 10, 6))
    }

    @Test("merges an adjacent boundary into start plus follow-up status")
    func mergesAdjacentBoundary() {
        let first = makeTask("需求评审", 9 * 60, 10 * 60)
        let second = makeTask("写代码", 10 * 60, 11 * 60)
        let plan = makePlan(day, [first, second])
        let earlier = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 0), plan: plan))
        let beforeBoundary = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 55),
            plan: plan,
            recorded: earlier.records
        ))

        let boundary = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0),
            plan: plan,
            recorded: earlier.records + beforeBoundary.records
        ))
        #expect(boundary.records.map(\.kind).sorted { $0.sortRank < $1.sortRank } == [.start, .end])
        #expect(boundary.records.allSatisfy { $0.state == .fired })
        #expect(boundary.actions == [.start(
            StartPrompt(date: day, taskID: second.id, title: second.title, startMinute: 600, endMinute: 660),
            followedBy: StatusPrompt(
                date: day,
                taskID: first.id,
                title: first.title,
                startMinute: 540,
                endMinute: 600,
                isPreviousTask: true
            )
        )])
        #expect(boundary.actions.count == 1)
    }

    @Test("skips the follow-up status when the previous task is already confirmed")
    func confirmedPreviousSkipsFollowUpStatus() {
        let first = makeTask("需求评审", 9 * 60, 10 * 60, status: .completed)
        let second = makeTask("写代码", 10 * 60, 11 * 60)
        let plan = makePlan(day, [first, second])
        let earlier = EventRecord(
            key: EventDerivation.eventKey(date: day, taskID: first.id, kind: .start, anchorMinute: 540),
            kind: .start,
            taskID: first.id,
            date: day,
            anchorMinute: 540,
            scheduledAt: at(day, 9, 0),
            state: .fired,
            recordedAt: at(day, 9, 0)
        )
        let boundary = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0),
            plan: plan,
            recorded: [earlier, firedRecord(first, .prewrap)]
        ))
        #expect(boundary.actions == [.start(
            StartPrompt(date: day, taskID: second.id, title: second.title, startMinute: 600, endMinute: 660),
            followedBy: nil
        )])
        #expect(boundary.records.count == 2)
        #expect(boundary.records.allSatisfy { $0.state == .fired })
        #expect(plan.tasks[1].status == .pending)
    }

    @Test("shows a standalone status prompt for the last task")
    func lastTaskGetsStandaloneStatus() {
        let first = makeTask("需求评审", 9 * 60, 10 * 60, status: .completed)
        let second = makeTask("写代码", 10 * 60, 11 * 60)
        let plan = makePlan(day, [first, second])
        let end = SchedulerEngine.reconcile(makeInput(now: at(day, 11, 0), plan: plan))
        #expect(end.actions == [.status(
            StatusPrompt(date: day, taskID: second.id, title: second.title, startMinute: 600, endMinute: 660, isPreviousTask: false)
        )])
        let endRecord = end.records.first { $0.taskID == second.id && $0.kind == .end }
        #expect(endRecord?.state == .fired)
    }

    @Test("records a prewrap for a confirmed task without showing a prompt")
    func confirmedTaskPrewrapIsQuiet() {
        let task = makeTask("写代码", 9 * 60, 10 * 60, status: .completed)
        let plan = makePlan(day, [task])
        let result = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 55),
            plan: plan,
            recorded: [firedRecord(task, .start)]
        ))
        #expect(result.actions.isEmpty)
        #expect(result.records.count == 1)
        #expect(result.records.first?.kind == .prewrap)
        #expect(result.records.first?.state == .fired)
    }

    @Test("fires at exactly 120 seconds late and suppresses at 121 seconds")
    func graceWindowBoundary() {
        let task = makeTask("写代码", 8 * 60, 9 * 60)
        let plan = makePlan(day, [task])

        let within = SchedulerEngine.reconcile(makeInput(now: at(day, 8, 2, second: 0), plan: plan))
        #expect(within.records.first?.state == .fired)
        #expect(within.actions.count == 1)

        let stale = SchedulerEngine.reconcile(makeInput(now: at(day, 8, 2, second: 1), plan: plan))
        #expect(stale.records.count == 1)
        #expect(stale.records.first?.state == .suppressed)
        #expect(stale.records.first?.reason == "stale")
        #expect(stale.actions.isEmpty)
        #expect(stale.nextFireDate == at(day, 8, 55))
    }

    @Test("paused reminders suppress due events and keep future ones scheduled")
    func pausedSuppressesDueEvents() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])
        let first = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 0), plan: plan, paused: true))
        #expect(first.actions.isEmpty)
        #expect(first.records.count == 1)
        #expect(first.records.first?.state == .suppressed)
        #expect(first.records.first?.reason == "paused")
        #expect(first.nextFireDate == at(day, 9, 55))

        let second = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 30),
            plan: plan,
            recorded: first.records,
            paused: true
        ))
        #expect(second.actions.isEmpty)
        #expect(second.records.isEmpty)
        #expect(second.nextFireDate == at(day, 9, 55))
    }

    @Test("locked with permission suppresses start but posts prewrap and end notifications")
    func lockedAuthorizedNotifications() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])

        let start = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 0), plan: plan, locked: true, authorized: true))
        #expect(start.actions.isEmpty)
        #expect(start.records.first?.state == .suppressed)
        #expect(start.records.first?.reason == "locked")
        #expect(start.nextFireDate == at(day, 9, 55))

        let prewrap = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 55),
            plan: plan,
            recorded: start.records,
            locked: true,
            authorized: true
        ))
        #expect(prewrap.records.first?.state == .fired)
        #expect(prewrap.actions == [.lockedNotification(LockedNotificationRequest(
            key: EventDerivation.eventKey(date: day, taskID: task.id, kind: .prewrap, anchorMinute: 600),
            kind: .prewrap,
            date: day,
            taskID: task.id,
            title: task.title,
            startMinute: 540,
            endMinute: 600
        ))])

        let end = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0),
            plan: plan,
            recorded: start.records + prewrap.records,
            locked: true,
            authorized: true
        ))
        #expect(end.records.first?.state == .fired)
        #expect(end.actions == [.lockedNotification(LockedNotificationRequest(
            key: EventDerivation.eventKey(date: day, taskID: task.id, kind: .end, anchorMinute: 600),
            kind: .end,
            date: day,
            taskID: task.id,
            title: task.title,
            startMinute: 540,
            endMinute: 600
        ))])
        #expect(end.nextFireDate == nil)
    }

    @Test("locked notifications carry the persisted sound preference")
    func lockedNotificationsRespectSoundSetting() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])

        let mutedPrewrap = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 55),
            plan: plan,
            locked: true,
            authorized: true,
            soundEnabled: false
        ))
        guard case .lockedNotification(let mutedRequest)? = mutedPrewrap.actions.first else {
            Issue.record("expected locked notification for muted prewrap")
            return
        }
        #expect(mutedRequest.kind == .prewrap)
        #expect(mutedRequest.soundEnabled == false)

        let mutedEnd = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0),
            plan: plan,
            recorded: mutedPrewrap.records,
            locked: true,
            authorized: true,
            soundEnabled: false
        ))
        guard case .lockedNotification(let mutedEndRequest)? = mutedEnd.actions.first else {
            Issue.record("expected locked notification for muted end")
            return
        }
        #expect(mutedEndRequest.kind == .end)
        #expect(mutedEndRequest.soundEnabled == false)

        let loudEnd = SchedulerEngine.reconcile(makeInput(
            now: at(day, 10, 0),
            plan: plan,
            locked: true,
            authorized: true
        ))
        guard case .lockedNotification(let loudRequest)? = loudEnd.actions.first else {
            Issue.record("expected locked notification for loud end")
            return
        }
        #expect(loudRequest.kind == .end)
        #expect(loudRequest.soundEnabled == true)
    }

    @Test("locked without permission suppresses every due event")
    func lockedUnauthorizedSuppressesAll() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])
        let start = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 0), plan: plan, locked: true))
        #expect(start.records.first?.state == .suppressed)
        #expect(start.records.first?.reason == "locked")
        #expect(start.actions.isEmpty)

        let prewrap = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 55), plan: plan, recorded: start.records, locked: true))
        #expect(prewrap.records.first?.state == .suppressed)
        #expect(prewrap.records.first?.reason == "locked")
        #expect(prewrap.actions.isEmpty)
    }

    @Test("locked prewrap for a confirmed task records without notifying")
    func lockedConfirmedTaskIsQuiet() {
        let task = makeTask("写代码", 9 * 60, 10 * 60, status: .completed)
        let plan = makePlan(day, [task])
        let end = SchedulerEngine.reconcile(makeInput(now: at(day, 10, 0), plan: plan, locked: true, authorized: true))
        #expect(end.records.first { $0.kind == .end }?.state == .fired)
        #expect(end.actions.isEmpty)
    }

    @Test("locked stale events are suppressed instead of notified")
    func lockedStaleEventsAreSuppressed() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])
        let late = SchedulerEngine.reconcile(makeInput(now: at(day, 10, 3), plan: plan, locked: true, authorized: true))
        #expect(late.actions.isEmpty)
        #expect(late.records.count == 3)
        #expect(late.records.allSatisfy { $0.state == .suppressed && $0.reason == "stale" })
    }

    @Test("suppressed start becomes a single resume card on allowed reasons")
    func resumeCardOnceForSuppressedStart() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])
        let first = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 30), reason: .launch, plan: plan))
        #expect(first.actions == [.resume(
            ResumePrompt(date: day, taskID: task.id, title: task.title, startMinute: 540, endMinute: 600)
        )])
        #expect(first.records.map(\.kind) == [.start, .resume])
        #expect(first.records.first?.state == .suppressed)
        #expect(first.records.first?.reason == "stale")
        #expect(first.records.last?.state == .fired)
        #expect(first.nextFireDate == at(day, 9, 55))

        let second = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 31),
            reason: .launch,
            plan: plan,
            recorded: first.records
        ))
        #expect(second.actions.isEmpty)
        #expect(second.records.isEmpty)
        #expect(second.nextFireDate == at(day, 9, 55))
    }

    @Test("resume card is limited to launch, wake, and unlock reasons")
    func resumeCardOnlyForAllowedReasons() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [task])
        let manual = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 30), reason: .manual, plan: plan))
        #expect(manual.actions.isEmpty)
        #expect(manual.records.map(\.kind) == [.start])
        #expect(manual.records.first?.state == .suppressed)
        #expect(manual.records.first?.reason == "stale")

        let lockedStart = EventRecord(
            key: EventDerivation.eventKey(date: day, taskID: task.id, kind: .start, anchorMinute: 540),
            kind: .start,
            taskID: task.id,
            date: day,
            anchorMinute: 540,
            scheduledAt: at(day, 9, 0),
            state: .suppressed,
            recordedAt: at(day, 9, 0),
            reason: "locked"
        )
        for reason in [ReconcileReason.launch, .wake, .unlock] {
            let result = SchedulerEngine.reconcile(makeInput(
                now: at(day, 9, 30),
                reason: reason,
                plan: plan,
                recorded: [lockedStart]
            ))
            #expect(result.actions == [.resume(
                ResumePrompt(date: day, taskID: task.id, title: task.title, startMinute: 540, endMinute: 600)
            )])
            #expect(result.records.count == 1)
            #expect(result.records.first?.kind == .resume)
        }
    }

    @Test("resume card is not shown for confirmed tasks or fired starts")
    func resumeCardSkippedWhenNotApplicable() {
        let confirmed = makeTask("写代码", 9 * 60, 10 * 60, status: .completed)
        let confirmedPlan = makePlan(day, [confirmed])
        let startRecord = EventRecord(
            key: EventDerivation.eventKey(date: day, taskID: confirmed.id, kind: .start, anchorMinute: 540),
            kind: .start,
            taskID: confirmed.id,
            date: day,
            anchorMinute: 540,
            scheduledAt: at(day, 9, 0),
            state: .suppressed,
            recordedAt: at(day, 9, 0),
            reason: "stale"
        )
        let suppressed = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 30),
            reason: .launch,
            plan: confirmedPlan,
            recorded: [startRecord]
        ))
        #expect(suppressed.actions.isEmpty)
        #expect(suppressed.records.isEmpty)

        let pending = makeTask("写代码", 9 * 60, 10 * 60)
        let pendingPlan = makePlan(day, [pending])
        let firedStart = EventRecord(
            key: EventDerivation.eventKey(date: day, taskID: pending.id, kind: .start, anchorMinute: 540),
            kind: .start,
            taskID: pending.id,
            date: day,
            anchorMinute: 540,
            scheduledAt: at(day, 9, 0),
            state: .fired,
            recordedAt: at(day, 9, 0)
        )
        let fired = SchedulerEngine.reconcile(makeInput(
            now: at(day, 9, 30),
            reason: .wake,
            plan: pendingPlan,
            recorded: [firedStart]
        ))
        #expect(fired.actions.isEmpty)
        #expect(fired.records.isEmpty)
        #expect(fired.nextFireDate == at(day, 9, 55))
    }

    @Test("wake after a long sleep suppresses stale events and shows only the current resume card")
    func wakeAfterLongSleepDoesNotBurst() {
        let first = makeTask("晨会", 8 * 60, 9 * 60)
        let second = makeTask("写代码", 9 * 60, 10 * 60)
        let plan = makePlan(day, [first, second])
        let result = SchedulerEngine.reconcile(makeInput(now: at(day, 9, 30), reason: .wake, plan: plan))
        #expect(result.actions == [.resume(
            ResumePrompt(date: day, taskID: second.id, title: second.title, startMinute: 540, endMinute: 600)
        )])
        let suppressed = result.records.filter { $0.state == .suppressed }
        #expect(suppressed.allSatisfy { $0.reason == "stale" })
        #expect(Set(suppressed.map(\.kind)) == [.start, .prewrap, .end])
        #expect(suppressed.count == 4)
        #expect(result.records.last?.kind == .resume)
        #expect(result.nextFireDate == at(day, 9, 55))
    }

    @Test("ignores missing or mismatched day plans")
    func ignoresMissingOrMismatchedPlan() {
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        let yesterday = makePlan("2026-12-13", [task])
        let now = at(day, 9, 0)
        let mismatched = SchedulerEngine.reconcile(makeInput(now: now, plan: yesterday))
        #expect(mismatched.records.isEmpty)
        #expect(mismatched.actions.isEmpty)
        #expect(mismatched.nextFireDate == nil)
        #expect(mismatched.nextMidnight == at("2026-12-15", 0, 0))

        let missing = SchedulerEngine.reconcile(makeInput(now: now, plan: nil))
        #expect(missing.records.isEmpty)
        #expect(missing.actions.isEmpty)
        #expect(missing.nextMidnight == at("2026-12-15", 0, 0))
    }
}

@MainActor
private final class Recorder: PromptPresenting {
    var starts: [(prompt: StartPrompt, followedBy: StatusPrompt?)] = []
    var prewarps: [PrewrapPrompt] = []
    var statuses: [StatusPrompt] = []
    var resumes: [ResumePrompt] = []
    var lockedRequests: [LockedNotificationRequest] = []
    var dismissCount = 0
    var onPresentStart: (@MainActor () -> Void)?

    func presentStart(_ prompt: StartPrompt, followedByStatus status: StatusPrompt?) {
        onPresentStart?()
        starts.append((prompt, status))
    }

    func presentPrewrap(_ prompt: PrewrapPrompt) {
        prewarps.append(prompt)
    }

    func presentStatus(_ prompt: StatusPrompt) {
        statuses.append(prompt)
    }

    func presentResumeCard(_ prompt: ResumePrompt) {
        resumes.append(prompt)
    }

    func presentLockedNotification(_ request: LockedNotificationRequest) {
        lockedRequests.append(request)
    }

    func dismissAll() {
        dismissCount += 1
    }
}

private final class NowBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Date

    init(_ value: Date) {
        self.value = value
    }

    var now: Date {
        get {
            lock.lock()
            defer { lock.unlock() }
            return value
        }
        set {
            lock.lock()
            value = newValue
            lock.unlock()
        }
    }
}

private final class FlagBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func set(_ newValue: Bool) {
        lock.lock()
        value = newValue
        lock.unlock()
    }

    var get: Bool {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

private final class MemoryEventLogStore: EventLogStore, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: [EventRecord]] = [:]
    private var failuresRemaining: Int

    init(failures: Int = 0) {
        failuresRemaining = failures
    }

    func records(for date: String) throws -> [EventRecord] {
        lock.lock()
        defer { lock.unlock() }
        return storage[date] ?? []
    }

    func append(_ records: [EventRecord], for date: String) throws {
        lock.lock()
        defer { lock.unlock() }
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            throw StoreError.io("simulated append failure")
        }
        storage[date, default: []].append(contentsOf: records)
    }

    var totalCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return storage.values.reduce(0) { $0 + $1.count }
    }
}

private func makeTempRoot() -> URL {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("daycue-scheduler-tests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}

@MainActor
private func waitUntil(timeout: TimeInterval, _ condition: @MainActor () -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if condition() { return true }
        try? await _Concurrency.Task.sleep(nanoseconds: 50_000_000)
    }
    return condition()
}

@MainActor
@Suite("SchedulerService")
struct SchedulerServiceTests {
    @Test("persists each record before presenting and never duplicates")
    func persistsBeforePresentingAndDeduplicates() async throws {
        let root = makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = FilePlanRepository(rootURL: root)
        let eventLog = FileEventLogStore(rootURL: root)
        let settingsStore = FileSettingsStore(rootURL: root)
        let task = makeTask("写周报", 9 * 60, 10 * 60)
        try repository.savePlan(makePlan(day, [task]))

        let nowBox = NowBox(at(day, 9, 0))
        let recorder = Recorder()
        let persistedBeforePresent = FlagBox()
        recorder.onPresentStart = {
            let records = (try? eventLog.records(for: day)) ?? []
            persistedBeforePresent.set(records.contains { $0.kind == .start && $0.taskID == task.id && $0.state == .fired })
        }
        let service = SchedulerService(
            planRepository: repository,
            eventLog: eventLog,
            settingsStore: settingsStore,
            presenter: recorder,
            now: { nowBox.now },
            calendar: { testCalendar() },
            isLocked: { false },
            notificationsAuthorized: { false },
            autoSchedule: false
        )
        await service.start()
        #expect(recorder.starts.count == 1)
        #expect(recorder.starts.first?.prompt.title == "写周报")
        #expect(recorder.starts.first?.followedBy == nil)
        #expect(persistedBeforePresent.get)
        #expect(try eventLog.records(for: day).count == 1)

        await service.reconcile(reason: .timer)
        #expect(recorder.starts.count == 1)
        #expect(try eventLog.records(for: day).count == 1)

        nowBox.now = at(day, 9, 55)
        await service.reconcile(reason: .timer)
        #expect(recorder.prewarps.count == 1)
        #expect(recorder.prewarps.first?.title == "写周报")
        #expect(try eventLog.records(for: day).count == 2)

        nowBox.now = at(day, 10, 0)
        await service.reconcile(reason: .timer)
        #expect(recorder.statuses.count == 1)
        #expect(recorder.statuses.first?.isPreviousTask == false)
        #expect(try eventLog.records(for: day).count == 3)
        #expect(try repository.loadPlan(for: day).plan?.tasks.first?.status == .pending)

        await service.reconcile(reason: .manual)
        #expect(recorder.starts.count == 1)
        #expect(recorder.prewarps.count == 1)
        #expect(recorder.statuses.count == 1)
        #expect(try eventLog.records(for: day).count == 3)
        await service.stop()
    }

    @Test("a failed append presents nothing and retries after the delay")
    func appendFailureRetriesBeforePresenting() async throws {
        let root = makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = FilePlanRepository(rootURL: root)
        let settingsStore = FileSettingsStore(rootURL: root)
        let task = makeTask("写周报", 9 * 60, 10 * 60)
        try repository.savePlan(makePlan(day, [task]))
        let eventLog = MemoryEventLogStore(failures: 1)

        let recorder = Recorder()
        let persistedBeforeRetryPresent = FlagBox()
        recorder.onPresentStart = {
            persistedBeforeRetryPresent.set(eventLog.totalCount == 1)
        }
        let service = SchedulerService(
            planRepository: repository,
            eventLog: eventLog,
            settingsStore: settingsStore,
            presenter: recorder,
            now: { at(day, 9, 0) },
            calendar: { testCalendar() },
            isLocked: { false },
            notificationsAuthorized: { false },
            autoSchedule: true
        )
        let startedAt = Date()
        await service.start()
        #expect(recorder.starts.isEmpty)
        #expect(eventLog.totalCount == 0)

        let delivered = await waitUntil(timeout: 7) { recorder.starts.count == 1 }
        let elapsed = Date().timeIntervalSince(startedAt)
        #expect(delivered)
        #expect(elapsed >= 4.5)
        #expect(recorder.starts.first?.prompt.title == "写周报")
        #expect(persistedBeforeRetryPresent.get)
        #expect(eventLog.totalCount == 1)
        await service.stop()
    }

    @Test("pending future event count reflects plan, records, and pause state")
    func pendingFutureEventCount() async throws {
        let root = makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = FilePlanRepository(rootURL: root)
        let eventLog = FileEventLogStore(rootURL: root)
        let settingsStore = FileSettingsStore(rootURL: root)
        let nowBox = NowBox(at(day, 8, 0))
        let recorder = Recorder()
        let service = SchedulerService(
            planRepository: repository,
            eventLog: eventLog,
            settingsStore: settingsStore,
            presenter: recorder,
            now: { nowBox.now },
            calendar: { testCalendar() },
            isLocked: { false },
            notificationsAuthorized: { false },
            autoSchedule: false
        )
        #expect(await service.pendingFutureEventCount() == 0)

        let longTask = makeTask("写周报", 9 * 60, 10 * 60)
        let shortTask = makeTask("站会", 9 * 60 + 5, 9 * 60 + 10)
        try repository.savePlan(makePlan(day, [longTask, shortTask]))
        #expect(await service.pendingFutureEventCount() == 5)

        await service.reconcile(reason: .manual)
        #expect(recorder.starts.isEmpty)
        #expect(await service.pendingFutureEventCount() == 5)

        nowBox.now = at(day, 9, 0)
        await service.reconcile(reason: .manual)
        #expect(recorder.starts.count == 1)
        #expect(recorder.starts.first?.prompt.taskID == longTask.id)
        #expect(await service.pendingFutureEventCount() == 4)

        var settings = settingsStore.loadSettings()
        settings.remindersPaused = true
        try settingsStore.saveSettings(settings)
        #expect(await service.pendingFutureEventCount() == 0)
        await service.stop()
    }

    @Test("launch during a task shows one resume card and keeps future events pending")
    func launchShowsResumeCard() async throws {
        let root = makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = FilePlanRepository(rootURL: root)
        let eventLog = FileEventLogStore(rootURL: root)
        let settingsStore = FileSettingsStore(rootURL: root)
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        try repository.savePlan(makePlan(day, [task]))
        let nowBox = NowBox(at(day, 9, 30))
        let recorder = Recorder()
        let service = SchedulerService(
            planRepository: repository,
            eventLog: eventLog,
            settingsStore: settingsStore,
            presenter: recorder,
            now: { nowBox.now },
            calendar: { testCalendar() },
            isLocked: { false },
            notificationsAuthorized: { false },
            autoSchedule: false
        )
        await service.start()
        #expect(recorder.resumes.count == 1)
        #expect(recorder.resumes.first?.title == "写代码")
        #expect(recorder.starts.isEmpty)
        #expect(recorder.prewarps.isEmpty)
        #expect(recorder.statuses.isEmpty)
        let records = try eventLog.records(for: day)
        #expect(Set(records.map(\.kind)) == [.start, .resume])
        #expect(records.first { $0.kind == .start }?.state == .suppressed)
        #expect(records.first { $0.kind == .start }?.reason == "stale")
        #expect(records.first { $0.kind == .resume }?.state == .fired)
        #expect(await service.pendingFutureEventCount() == 2)

        await service.reconcile(reason: .manual)
        #expect(recorder.resumes.count == 1)
        #expect(recorder.starts.isEmpty)

        nowBox.now = at(day, 9, 55)
        await service.reconcile(reason: .timer)
        #expect(recorder.resumes.count == 1)
        #expect(recorder.prewarps.count == 1)
        await service.stop()
    }

    @Test("schedules the next event automatically without a manual reconcile")
    func eventTimerFiresOnSchedule() async throws {
        let root = makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = FilePlanRepository(rootURL: root)
        let eventLog = FileEventLogStore(rootURL: root)
        let settingsStore = FileSettingsStore(rootURL: root)
        let task = makeTask("写代码", 9 * 60, 10 * 60)
        try repository.savePlan(makePlan(day, [task]))
        let nowBox = NowBox(at(day, 8, 59, second: 59))
        let recorder = Recorder()
        let service = SchedulerService(
            planRepository: repository,
            eventLog: eventLog,
            settingsStore: settingsStore,
            presenter: recorder,
            now: { nowBox.now },
            calendar: { testCalendar() },
            isLocked: { false },
            notificationsAuthorized: { false },
            autoSchedule: true
        )
        await service.reconcile(reason: .manual)
        #expect(recorder.starts.isEmpty)
        nowBox.now = at(day, 9, 0)
        let delivered = await waitUntil(timeout: 3) { recorder.starts.count == 1 }
        #expect(delivered)
        #expect(recorder.starts.first?.prompt.title == "写代码")
        await service.stop()
    }
}
