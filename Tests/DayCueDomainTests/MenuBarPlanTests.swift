import Foundation
import Testing
@testable import DayCueDomain

private let digestDate = "2026-12-15"

private func task(
    _ title: String,
    _ start: Int,
    _ end: Int,
    status: TaskStatus = .pending
) -> Task {
    Task(
        title: title,
        startMinute: start,
        endMinute: end,
        status: status,
        createdAt: Date(timeIntervalSince1970: 0),
        updatedAt: Date(timeIntervalSince1970: 0)
    )
}

@Suite struct MenuBarPlanDigestTests {
    @Test func keepsCurrentThenNearestOnEitherSideInTimeOrder() {
        let tasks = [
            task("早会", 540, 600),
            task("写方案", 600, 660),
            task("评审", 720, 780),
            task("复盘", 840, 900),
            task("收尾", 960, 1020)
        ]
        let entries = MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: 650, limit: 4)
        #expect(entries.map(\.task.title) == ["早会", "写方案", "评审", "复盘"])
        #expect(entries.map(\.phase) == [.ended, .current, .upcoming, .upcoming])
        #expect(entries.map(\.badgeText) == ["未确认", "进行中", "待开始", "待开始"])
    }

    @Test func picksNearestPastOverDistantFuture() {
        let tasks = [
            task("刚刚结束", 540, 600),
            task("很久以后", 1080, 1140)
        ]
        let entries = MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: 605, limit: 1)
        #expect(entries.map(\.task.title) == ["刚刚结束"])
        #expect(entries.first?.phase == .ended)
    }

    @Test func boundaryMinuteStartsNewTaskAsCurrent() {
        let tasks = [
            task("上一项", 540, 600),
            task("下一项", 600, 660)
        ]
        let entries = MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: 600, limit: 2)
        #expect(entries.map(\.task.title) == ["上一项", "下一项"])
        #expect(entries.map(\.phase) == [.ended, .current])
    }

    @Test func showsConfirmedStatusInsteadOfPhaseLabel() {
        let tasks = [
            task("已完成的事", 540, 600, status: .completed),
            task("跳过的事", 600, 660, status: .skipped)
        ]
        let entries = MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: 610, limit: 2)
        #expect(entries.map(\.badgeText) == ["已完成", "跳过"])
    }

    @Test func handlesEmptyAndZeroLimit() {
        #expect(MenuBarPlanDigest.nearestEntries(from: [], atMinute: 600).isEmpty)
        let tasks = [task("唯一任务", 540, 600)]
        #expect(MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: 600, limit: 0).isEmpty)
    }

    @Test func tieBreaksChronologically() {
        let tasks = [
            task("之后", 610, 670),
            task("之前", 540, 590)
        ]
        let entries = MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: 600, limit: 2)
        #expect(entries.map(\.task.title) == ["之前", "之后"])
        #expect(entries.map(\.phase) == [.ended, .upcoming])
    }
}
