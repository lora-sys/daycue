import Foundation

public enum TaskTimePhase: String, Equatable, Sendable {
    case current
    case upcoming
    case ended
}

public struct MenuBarPlanEntry: Identifiable, Equatable, Sendable {
    public let task: Task
    public let phase: TaskTimePhase

    public init(task: Task, phase: TaskTimePhase) {
        self.task = task
        self.phase = phase
    }

    public var id: UUID { task.id }

    public var badgeText: String {
        if task.status != .pending {
            return task.status.displayName
        }
        switch phase {
        case .current: return "进行中"
        case .upcoming: return "待开始"
        case .ended: return "未确认"
        }
    }
}

public enum MenuBarPlanDigest {
    public static let defaultLimit = 4

    public static func nearestEntries(
        from tasks: [Task],
        atMinute nowMinute: Int,
        limit: Int = defaultLimit
    ) -> [MenuBarPlanEntry] {
        guard limit > 0, !tasks.isEmpty else { return [] }
        let ranked = tasks.map { task -> (task: Task, phase: TaskTimePhase, distance: Int) in
            let phase: TaskTimePhase
            let distance: Int
            if nowMinute < task.startMinute {
                phase = .upcoming
                distance = task.startMinute - nowMinute
            } else if nowMinute < task.endMinute {
                phase = .current
                distance = 0
            } else {
                phase = .ended
                distance = nowMinute - task.endMinute
            }
            return (task, phase, distance)
        }
        .sorted { lhs, rhs in
            if lhs.distance != rhs.distance { return lhs.distance < rhs.distance }
            if lhs.task.startMinute != rhs.task.startMinute { return lhs.task.startMinute < rhs.task.startMinute }
            if lhs.task.endMinute != rhs.task.endMinute { return lhs.task.endMinute < rhs.task.endMinute }
            return lhs.task.id.uuidString < rhs.task.id.uuidString
        }
        let selected = ranked.prefix(limit).map { MenuBarPlanEntry(task: $0.task, phase: $0.phase) }
        return selected.sorted { lhs, rhs in
            if lhs.task.startMinute != rhs.task.startMinute { return lhs.task.startMinute < rhs.task.startMinute }
            if lhs.task.endMinute != rhs.task.endMinute { return lhs.task.endMinute < rhs.task.endMinute }
            return lhs.task.id.uuidString < rhs.task.id.uuidString
        }
    }
}
