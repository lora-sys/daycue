import Foundation
import Testing
@testable import DayCueDomain

private let fixedCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    calendar.locale = Locale(identifier: "zh_CN")
    return calendar
}()
private let clock = DayClock(calendar: fixedCalendar)
private let dateKey = "2026-12-14"

private func at(_ minute: Int, key: String = dateKey, seconds: Int = 0) -> Date {
    clock.startOfDay(forKey: key)!.addingTimeInterval(TimeInterval(minute * 60 + seconds))
}

private func successTasks(_ result: Result<[Task], ValidationFailure>) -> [Task]? {
    try? result.get()
}

private func failureIssues(_ result: Result<[Task], ValidationFailure>) -> [ValidationIssue] {
    if case .failure(let failure) = result { return failure.issues }
    return []
}

@Suite struct TimeTextTests {
    @Test func formatsMinutes() {
        #expect(TimeText.format(minute: 0) == "00:00")
        #expect(TimeText.format(minute: 555) == "09:15")
        #expect(TimeText.format(minute: 1439) == "23:59")
        #expect(TimeText.format(minute: 1440) == "24:00")
    }

    @Test func parsesAcceptedFormats() {
        #expect(TimeText.parse("9:30") == 570)
        #expect(TimeText.parse("09:30") == 570)
        #expect(TimeText.parse(" 23:59 ") == 1439)
        #expect(TimeText.parse("0:00") == 0)
        #expect(TimeText.parse("24:00") == 1440)
    }

    @Test func rejectsInvalidFormats() {
        for raw in ["24:01", "09:60", "9:3", "09:30:00", "ab:cd", "", "09", "-1:00", "09:5a"] {
            #expect(TimeText.parse(raw) == nil, "expected nil for \(raw)")
        }
    }
}

@Suite struct DayClockTests {
    @Test func mapsMinutesToWallClock() {
        #expect(clock.date(forMinute: 570, onDateKey: dateKey) == at(570))
        #expect(clock.date(forMinute: 0, onDateKey: dateKey) == at(0))
        #expect(clock.date(forMinute: 1440, onDateKey: dateKey) == clock.startOfDay(forKey: "2026-12-15"))
        #expect(clock.dateKey(for: at(0)) == dateKey)
        #expect(clock.dateKey(for: at(1439)) == dateKey)
        #expect(clock.dateKey(for: at(1440)) == "2026-12-15")
    }

    @Test func rejectsInvalidDateKeys() {
        #expect(clock.isValidDateKey("2026-12-14"))
        #expect(!clock.isValidDateKey("2026-02-30"))
        #expect(!clock.isValidDateKey("2026-13-01"))
        #expect(!clock.isValidDateKey("2026-1-1"))
        #expect(!clock.isValidDateKey("not-a-date"))
        #expect(clock.startOfDay(forKey: "2026-02-30") == nil)
    }

    @Test func displaysShortDateWithWeekday() {
        #expect(DateDisplay.shortDate(forKey: dateKey, clock: clock) == "12月14日 周一")
        #expect(DateDisplay.shortDate(forKey: "2026-12-15", clock: clock) == "12月15日 周二")
        #expect(clock.weekdayIndex(forKey: dateKey) == 2)
    }

    @Test func nextMidnightIsNextCalendarDayStart() {
        let midnight = clock.nextMidnight(after: at(600))
        #expect(midnight == clock.startOfDay(forKey: "2026-12-15"))
    }
}

@Suite struct PlanValidatorTests {
    @Test func acceptsValidPlanAndSortsByStart() {
        let firstID = UUID()
        let secondID = UUID()
        let drafts = [
            TaskDraft(id: secondID, title: " 学习 Agent ", startText: "11:00", endText: "12:00"),
            TaskDraft(id: firstID, title: "开发网站", startText: "9:00", endText: "11:00"),
        ]
        let now = at(480)
        let result = PlanValidator.buildTasks(from: drafts, existing: [], now: now)
        guard let tasks = successTasks(result) else {
            Issue.record("expected success, got \(failureIssues(result))")
            return
        }
        #expect(tasks.count == 2)
        #expect(tasks[0].id == firstID)
        #expect(tasks[0].title == "开发网站")
        #expect(tasks[0].startMinute == 540)
        #expect(tasks[0].endMinute == 660)
        #expect(tasks[0].status == .pending)
        #expect(tasks[0].confirmedAt == nil)
        #expect(tasks[0].createdAt == now)
        #expect(tasks[0].timeRangeText == "09:00–11:00")
        #expect(tasks[1].id == secondID)
        #expect(tasks[1].title == "学习 Agent")
        #expect(tasks[1].startMinute == 660)
    }

    @Test func rejectsEmptyTitle() {
        let id = UUID()
        let result = PlanValidator.buildTasks(
            from: [TaskDraft(id: id, title: "   ", startText: "09:00", endText: "10:00")],
            existing: [],
            now: at(480)
        )
        let issues = failureIssues(result)
        #expect(issues.count == 1)
        #expect(issues.first?.taskID == id)
        #expect(issues.first?.field == .title)
        #expect(issues.first?.message == "请输入任务名称。")
        #expect(successTasks(result) == nil)
    }

    @Test func rejectsBadTimeFormats() {
        let id = UUID()
        let result = PlanValidator.buildTasks(
            from: [TaskDraft(id: id, title: "任务", startText: "9:5", endText: "25:00")],
            existing: [],
            now: at(480)
        )
        let issues = failureIssues(result)
        #expect(issues.contains { $0.field == .start && $0.message == PlanValidator.timeFormatMessage })
        #expect(issues.contains { $0.field == .end && $0.message == PlanValidator.timeFormatMessage })
    }

    @Test func rejectsStartAt2400AndEndBeforeOrEqualStart() {
        let startAtMidnightID = UUID()
        let midnightResult = PlanValidator.buildTasks(
            from: [TaskDraft(id: startAtMidnightID, title: "深夜", startText: "24:00", endText: "24:00")],
            existing: [],
            now: at(480)
        )
        let midnightIssues = failureIssues(midnightResult)
        #expect(midnightIssues.contains { $0.field == .start && $0.message.contains("23:59") })

        let equalID = UUID()
        let equalResult = PlanValidator.buildTasks(
            from: [TaskDraft(id: equalID, title: "站会", startText: "10:00", endText: "10:00")],
            existing: [],
            now: at(480)
        )
        let equalIssues = failureIssues(equalResult)
        #expect(equalIssues.contains { $0.field == .end && $0.message == "「站会」的结束时间必须晚于开始时间。" })

        let reversedResult = PlanValidator.buildTasks(
            from: [TaskDraft(id: UUID(), title: "倒序", startText: "10:00", endText: "09:00")],
            existing: [],
            now: at(480)
        )
        #expect(failureIssues(reversedResult).contains { $0.field == .end && $0.message.contains("必须晚于开始时间") })
    }

    @Test func allowsEndAt2400() {
        let result = PlanValidator.buildTasks(
            from: [TaskDraft(title: "晚间收尾", startText: "23:00", endText: "24:00")],
            existing: [],
            now: at(480)
        )
        guard let tasks = successTasks(result) else {
            Issue.record("expected success, got \(failureIssues(result))")
            return
        }
        #expect(tasks.first?.endMinute == 1440)
        #expect(tasks.first?.timeRangeText == "23:00–24:00")
    }

    @Test func rejectsOverlapAndReportsLaterTask() {
        let earlyID = UUID()
        let lateID = UUID()
        let drafts = [
            TaskDraft(id: lateID, title: "写周报", startText: "10:00", endText: "12:00"),
            TaskDraft(id: earlyID, title: "开发网站", startText: "09:00", endText: "11:00"),
        ]
        let result = PlanValidator.buildTasks(from: drafts, existing: [], now: at(480))
        let issues = failureIssues(result)
        #expect(issues.count == 1)
        #expect(issues.first?.taskID == lateID)
        #expect(issues.first?.field == .start)
        #expect(issues.first?.message == "「写周报」与「开发网站 09:00–11:00」时间重叠，请调整时间段。")
        #expect(successTasks(result) == nil)
    }

    @Test func allowsTouchingBoundariesAndRejectsNestedOverlap() {
        let touching = [
            TaskDraft(title: "A", startText: "09:00", endText: "10:00"),
            TaskDraft(title: "B", startText: "10:00", endText: "11:00"),
            TaskDraft(title: "C", startText: "11:00", endText: "12:00"),
        ]
        let touchingResult = PlanValidator.buildTasks(from: touching, existing: [], now: at(480))
        #expect(successTasks(touchingResult)?.count == 3)

        let outerID = UUID()
        let innerID = UUID()
        let nested = [
            TaskDraft(id: outerID, title: "长任务", startText: "09:00", endText: "12:00"),
            TaskDraft(id: innerID, title: "短任务", startText: "10:00", endText: "11:00"),
        ]
        let nestedIssues = failureIssues(PlanValidator.buildTasks(from: nested, existing: [], now: at(480)))
        #expect(nestedIssues.count == 1)
        #expect(nestedIssues.first?.taskID == innerID)
        #expect(nestedIssues.first?.message.contains("时间重叠") == true)
    }

    @Test func preservesExistingStatusTimestampsAndConfirmedAt() {
        let confirmedAt = at(700)
        let existing = Task(
            id: UUID(),
            title: "开发网站",
            startMinute: 540,
            endMinute: 660,
            status: .completed,
            confirmedAt: confirmedAt,
            createdAt: at(400),
            updatedAt: at(650)
        )
        let now = at(720)
        let unchangedDrafts = [
            TaskDraft(id: existing.id, title: "开发网站", startText: "09:00", endText: "11:00"),
            TaskDraft(title: "学习 Agent", startText: "11:00", endText: "12:00"),
        ]
        guard let unchanged = successTasks(PlanValidator.buildTasks(from: unchangedDrafts, existing: [existing], now: now)) else {
            Issue.record("expected success")
            return
        }
        #expect(unchanged[0].status == .completed)
        #expect(unchanged[0].confirmedAt == confirmedAt)
        #expect(unchanged[0].updatedAt == at(650))
        #expect(unchanged[0].createdAt == at(400))
        #expect(unchanged[1].status == .pending)
        #expect(unchanged[1].createdAt == now)

        let editedDrafts = [
            TaskDraft(id: existing.id, title: "开发网站 V2", startText: "09:00", endText: "11:00"),
            TaskDraft(title: "学习 Agent", startText: "11:00", endText: "12:00"),
        ]
        guard let edited = successTasks(PlanValidator.buildTasks(from: editedDrafts, existing: [existing], now: now)) else {
            Issue.record("expected success")
            return
        }
        #expect(edited[0].title == "开发网站 V2")
        #expect(edited[0].status == .completed)
        #expect(edited[0].confirmedAt == confirmedAt)
        #expect(edited[0].updatedAt == now)
    }

    @Test func enforcesLimits() {
        let tooMany = (0..<(Timing.maxTasksPerDay + 1)).map { index in
            TaskDraft(title: "任务 \(index)", startText: "09:00", endText: "10:00")
        }
        let manyIssues = failureIssues(PlanValidator.buildTasks(from: tooMany, existing: [], now: at(480)))
        #expect(manyIssues.contains { $0.message.contains("不能超过 \(Timing.maxTasksPerDay)") })

        let longTitle = String(repeating: "长", count: Timing.maxTitleLength + 1)
        let longResult = PlanValidator.buildTasks(
            from: [TaskDraft(title: longTitle, startText: "09:00", endText: "10:00")],
            existing: [],
            now: at(480)
        )
        let longIssues = failureIssues(longResult)
        #expect(longIssues.count == 1)
        #expect(longIssues.first?.field == .title)
        #expect(longIssues.first?.message.contains("不能超过 \(Timing.maxTitleLength)") == true)
    }
}

@Suite struct EventDerivationTests {
    @Test func derivesStartPrewrapEndForLongTask() {
        let task = Task(title: "开发网站", startMinute: 540, endMinute: 660, createdAt: at(400), updatedAt: at(400))
        let plan = DailyPlan(date: dateKey, tasks: [task], savedAt: at(400))
        let events = EventDerivation.events(for: plan, clock: clock)
        #expect(events.count == 3)

        let start = events.first { $0.kind == .start }
        #expect(start?.minuteOfDay == 540)
        #expect(start?.anchorMinute == 540)
        #expect(start?.scheduledAt == at(540))
        #expect(start?.key == "2026-12-14|\(task.id.uuidString)|start|540")

        let prewrap = events.first { $0.kind == .prewrap }
        #expect(prewrap?.minuteOfDay == 655)
        #expect(prewrap?.anchorMinute == 660)
        #expect(prewrap?.scheduledAt == at(655))
        #expect(prewrap?.key == "2026-12-14|\(task.id.uuidString)|prewrap|660")

        let end = events.first { $0.kind == .end }
        #expect(end?.minuteOfDay == 660)
        #expect(end?.anchorMinute == 660)
        #expect(end?.scheduledAt == at(660))
        #expect(end?.key == "2026-12-14|\(task.id.uuidString)|end|660")
    }

    @Test func omitsPrewrapWhenDurationIsFiveMinutesOrLess() {
        let exactlyFive = Task(title: "短任务", startMinute: 540, endMinute: 545, createdAt: at(400), updatedAt: at(400))
        let plan = DailyPlan(date: dateKey, tasks: [exactlyFive], savedAt: at(400))
        let events = EventDerivation.events(for: plan, clock: clock)
        #expect(events.map(\.kind) == [.start, .end])

        let sixMinutes = Task(title: "六分钟", startMinute: 540, endMinute: 546, createdAt: at(400), updatedAt: at(400))
        let sixPlan = DailyPlan(date: dateKey, tasks: [sixMinutes], savedAt: at(400))
        let sixEvents = EventDerivation.events(for: sixPlan, clock: clock)
        let prewrap = sixEvents.first { $0.kind == .prewrap }
        #expect(prewrap?.minuteOfDay == 541)
        #expect(prewrap?.scheduledAt == at(541))
        #expect(prewrap?.anchorMinute == 546)
    }

    @Test func eventKeysAreStableAndChangeWithAnchorOrKind() {
        let id = UUID()
        let base = EventDerivation.eventKey(date: dateKey, taskID: id, kind: .start, anchorMinute: 540)
        #expect(base == EventDerivation.eventKey(date: dateKey, taskID: id, kind: .start, anchorMinute: 540))
        #expect(base != EventDerivation.eventKey(date: dateKey, taskID: id, kind: .start, anchorMinute: 541))
        #expect(base != EventDerivation.eventKey(date: dateKey, taskID: id, kind: .end, anchorMinute: 540))
        #expect(base != EventDerivation.eventKey(date: dateKey, taskID: UUID(), kind: .start, anchorMinute: 540))
        #expect(base != EventDerivation.eventKey(date: "2026-12-15", taskID: id, kind: .start, anchorMinute: 540))
    }

    @Test func resolvesEndAt2400ToNextDayMidnight() {
        let task = Task(title: "晚间", startMinute: 1380, endMinute: 1440, createdAt: at(400), updatedAt: at(400))
        let plan = DailyPlan(date: dateKey, tasks: [task], savedAt: at(400))
        let events = EventDerivation.events(for: plan, clock: clock)
        let end = events.first { $0.kind == .end }
        #expect(end?.scheduledAt == clock.startOfDay(forKey: "2026-12-15"))
        let prewrap = events.first { $0.kind == .prewrap }
        #expect(prewrap?.minuteOfDay == 1435)
        #expect(prewrap?.scheduledAt == at(1435))
    }

    @Test func ordersEventsByTimeThenKind() {
        let taskA = Task(title: "A", startMinute: 540, endMinute: 600, createdAt: at(400), updatedAt: at(400))
        let taskB = Task(title: "B", startMinute: 600, endMinute: 660, createdAt: at(400), updatedAt: at(400))
        let plan = DailyPlan(date: dateKey, tasks: [taskB, taskA], savedAt: at(400))
        let events = EventDerivation.events(for: plan, clock: clock)
        #expect(events.map(\.scheduledAt) == events.map(\.scheduledAt).sorted())
        let atBoundary = events.filter { $0.scheduledAt == at(600) }
        #expect(atBoundary.map(\.kind) == [.start, .end])
    }
}
