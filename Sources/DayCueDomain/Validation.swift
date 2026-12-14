import Foundation

public struct TaskDraft: Identifiable, Equatable, Sendable, Hashable {
    public var id: UUID
    public var title: String
    public var startText: String
    public var endText: String

    public init(id: UUID = UUID(), title: String = "", startText: String = "", endText: String = "") {
        self.id = id
        self.title = title
        self.startText = startText
        self.endText = endText
    }

    public init(task: Task) {
        self.id = task.id
        self.title = task.title
        self.startText = TimeText.format(minute: task.startMinute)
        self.endText = TimeText.format(minute: task.endMinute)
    }
}

public enum TaskField: String, Sendable, Hashable {
    case title
    case start
    case end
}

public struct ValidationIssue: Equatable, Sendable, Hashable {
    public let taskID: UUID
    public let field: TaskField
    public let message: String

    public init(taskID: UUID, field: TaskField, message: String) {
        self.taskID = taskID
        self.field = field
        self.message = message
    }
}

public struct ValidationFailure: Error, Equatable, Sendable {
    public let issues: [ValidationIssue]

    public init(issues: [ValidationIssue]) {
        self.issues = issues
    }
}

public enum PlanValidator {
    public static let timeFormatMessage = "时间格式应为 24 小时制 HH:mm，例如 09:30。"

    public static func buildTasks(
        from drafts: [TaskDraft],
        existing: [Task],
        now: Date
    ) -> Result<[Task], ValidationFailure> {
        var issues: [ValidationIssue] = []
        let existingByID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })

        if drafts.count > Timing.maxTasksPerDay {
            let anchor = drafts.first?.id ?? UUID()
            issues.append(ValidationIssue(
                taskID: anchor,
                field: .title,
                message: "单日任务不能超过 \(Timing.maxTasksPerDay) 条。"
            ))
        }

        struct Parsed {
            let index: Int
            let draft: TaskDraft
            let title: String
            let start: Int?
            let end: Int?
            let displayName: String
        }

        var parsed: [Parsed] = []
        for (index, draft) in drafts.enumerated() {
            let trimmedTitle = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallbackName = trimmedTitle.isEmpty ? "第 \(index + 1) 项任务" : trimmedTitle
            var start: Int?
            var end: Int?

            if trimmedTitle.isEmpty {
                issues.append(ValidationIssue(taskID: draft.id, field: .title, message: "请输入任务名称。"))
            } else if trimmedTitle.count > Timing.maxTitleLength {
                issues.append(ValidationIssue(
                    taskID: draft.id,
                    field: .title,
                    message: "任务名称不能超过 \(Timing.maxTitleLength) 个字符。"
                ))
            }

            if let startValue = TimeText.parse(draft.startText) {
                if startValue >= 1440 {
                    issues.append(ValidationIssue(
                        taskID: draft.id,
                        field: .start,
                        message: "开始时间必须在 00:00 至 23:59 之间。"
                    ))
                } else {
                    start = startValue
                }
            } else {
                issues.append(ValidationIssue(taskID: draft.id, field: .start, message: timeFormatMessage))
            }

            if let endValue = TimeText.parse(draft.endText) {
                end = endValue
            } else {
                issues.append(ValidationIssue(taskID: draft.id, field: .end, message: timeFormatMessage))
            }

            if let start, let end, end <= start {
                issues.append(ValidationIssue(
                    taskID: draft.id,
                    field: .end,
                    message: "「\(fallbackName)」的结束时间必须晚于开始时间。"
                ))
            }

            parsed.append(Parsed(index: index, draft: draft, title: trimmedTitle, start: start, end: end, displayName: fallbackName))
        }

        let timed = parsed.filter { $0.start != nil && $0.end != nil }
        if timed.count > 1 {
            for i in 0..<(timed.count - 1) {
                for j in (i + 1)..<timed.count {
                    let a = timed[i]
                    let b = timed[j]
                    guard let aStart = a.start, let aEnd = a.end, let bStart = b.start, let bEnd = b.end else { continue }
                    guard aStart < bEnd && bStart < aEnd else { continue }
                    guard aEnd > aStart, bEnd > bStart else { continue }
                    let earlier: Parsed
                    let later: Parsed
                    if aStart <= bStart {
                        earlier = a
                        later = b
                    } else {
                        earlier = b
                        later = a
                    }
                    let range = "\(TimeText.format(minute: earlier.start ?? 0))–\(TimeText.format(minute: earlier.end ?? 0))"
                    issues.append(ValidationIssue(
                        taskID: later.draft.id,
                        field: .start,
                        message: "「\(later.displayName)」与「\(earlier.displayName) \(range)」时间重叠，请调整时间段。"
                    ))
                }
            }
        }

        if !issues.isEmpty {
            return .failure(ValidationFailure(issues: issues))
        }

        var tasks: [Task] = []
        tasks.reserveCapacity(parsed.count)
        for item in parsed {
            guard let start = item.start, let end = item.end else { continue }
            if let previous = existingByID[item.draft.id] {
                let changed = previous.title != item.title || previous.startMinute != start || previous.endMinute != end
                var task = previous
                task.title = item.title
                task.startMinute = start
                task.endMinute = end
                task.updatedAt = changed ? now : previous.updatedAt
                tasks.append(task)
            } else {
                tasks.append(Task(
                    id: item.draft.id,
                    title: item.title,
                    startMinute: start,
                    endMinute: end,
                    status: .pending,
                    confirmedAt: nil,
                    createdAt: now,
                    updatedAt: now
                ))
            }
        }
        tasks.sort { lhs, rhs in
            if lhs.startMinute != rhs.startMinute { return lhs.startMinute < rhs.startMinute }
            if lhs.endMinute != rhs.endMinute { return lhs.endMinute < rhs.endMinute }
            return lhs.createdAt < rhs.createdAt
        }
        return .success(tasks)
    }
}
