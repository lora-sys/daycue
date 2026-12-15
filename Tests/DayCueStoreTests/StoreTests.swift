import DayCueDomain
import Foundation
import Testing
@testable import DayCueStore

private let dateKey = "2026-12-14"

private func makeTempDir() -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("daycue-tests-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func removeTempDir(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
}

private func timestamp(_ seconds: TimeInterval) -> Date {
    Date(timeIntervalSince1970: seconds)
}

private func samplePlan(date: String = dateKey, savedAt: Date = timestamp(1_800_000_000)) -> DailyPlan {
    let first = Task(
        id: UUID(),
        title: "开发网站",
        startMinute: 540,
        endMinute: 660,
        status: .pending,
        confirmedAt: nil,
        createdAt: savedAt,
        updatedAt: savedAt
    )
    let second = Task(
        id: UUID(),
        title: "学习 Agent",
        startMinute: 660,
        endMinute: 720,
        status: .pending,
        confirmedAt: nil,
        createdAt: savedAt,
        updatedAt: savedAt
    )
    return DailyPlan(date: date, tasks: [first, second], savedAt: savedAt)
}

@Suite struct PlanRepositoryTests {
    @Test func savesLoadsAndUpdatesStatusImmediately() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)
        let plan = samplePlan()
        try repository.savePlan(plan)

        let loaded = try repository.loadPlan(for: dateKey)
        #expect(!loaded.isReadOnly)
        #expect(loaded.warning == nil)
        #expect(loaded.plan == plan)

        let firstID = plan.tasks[0].id
        let confirmedAt = timestamp(1_800_000_600)
        let updated = try repository.updateStatus(date: dateKey, taskID: firstID, status: .completed, at: confirmedAt)
        #expect(updated.tasks[0].status == .completed)
        #expect(updated.tasks[0].confirmedAt == confirmedAt)
        #expect(updated.tasks[0].updatedAt == confirmedAt)
        #expect(updated.tasks[1].status == .pending)
        #expect(updated.savedAt == confirmedAt)

        let reloaded = try repository.loadPlan(for: dateKey)
        #expect(reloaded.plan?.tasks[0].status == .completed)
        #expect(reloaded.plan?.tasks[0].confirmedAt == confirmedAt)
        #expect(reloaded.plan?.tasks[1].status == .pending)

        let reset = try repository.updateStatus(date: dateKey, taskID: firstID, status: .pending, at: timestamp(1_800_000_700))
        #expect(reset.tasks[0].status == .pending)
        #expect(reset.tasks[0].confirmedAt == nil)

        let skipped = try repository.updateStatus(date: dateKey, taskID: plan.tasks[1].id, status: .skipped, at: timestamp(1_800_000_800))
        #expect(skipped.tasks[1].status == .skipped)
        #expect(skipped.tasks[1].confirmedAt == timestamp(1_800_000_800))
    }

    @Test func reportsMissingPlanAndUnknownTask() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)

        let missing = try repository.loadPlan(for: dateKey)
        #expect(missing.plan == nil)
        #expect(missing.warning == nil)
        #expect(!missing.isReadOnly)

        #expect(throws: StoreError.planNotFound(dateKey)) {
            _ = try repository.updateStatus(date: dateKey, taskID: UUID(), status: .completed, at: Date())
        }

        let plan = samplePlan()
        try repository.savePlan(plan)
        #expect(throws: StoreError.taskNotFound) {
            _ = try repository.updateStatus(date: dateKey, taskID: UUID(), status: .completed, at: Date())
        }
    }

    @Test func listsValidDatesNewestFirst() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)
        try repository.savePlan(samplePlan(date: "2026-12-12"))
        try repository.savePlan(samplePlan(date: "2026-12-14"))
        try repository.savePlan(samplePlan(date: "2026-12-13"))

        let plansDir = root.appendingPathComponent("plans", isDirectory: true)
        try Data("notes".utf8).write(to: plansDir.appendingPathComponent("notes.json"))
        try Data("bad date".utf8).write(to: plansDir.appendingPathComponent("2026-02-30.json"))
        try Data("not json".utf8).write(to: plansDir.appendingPathComponent("readme.txt"))

        #expect(try repository.listDates() == ["2026-12-14", "2026-12-13", "2026-12-12"])
    }

    @Test func rejectsInvalidDateKeys() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)
        #expect(throws: StoreError.invalidDate("2026-02-30")) {
            _ = try repository.loadPlan(for: "2026-02-30")
        }
        #expect(throws: StoreError.invalidDate("bad")) {
            try repository.savePlan(samplePlan(date: "bad"))
        }
    }

    @Test func recoversFromBackupWhenMainIsCorrupt() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)
        let first = samplePlan(savedAt: timestamp(1_800_000_000))
        try repository.savePlan(first)
        let second = DailyPlan(date: dateKey, tasks: [], savedAt: timestamp(1_800_000_100))
        try repository.savePlan(second)

        let mainURL = root.appendingPathComponent("plans/\(dateKey).json")
        let backupURL = root.appendingPathComponent("plans/\(dateKey).json.bak")
        #expect(FileManager.default.fileExists(atPath: backupURL.path))
        try Data("{ definitely not json".utf8).write(to: mainURL)

        let outcome = try repository.loadPlan(for: dateKey)
        #expect(outcome.warning == "主文件已损坏，已从备份恢复。")
        #expect(outcome.plan?.tasks.map(\.title) == ["开发网站", "学习 Agent"])
        #expect(!outcome.isReadOnly)

        let repaired = DailyPlan(date: dateKey, tasks: first.tasks, savedAt: timestamp(1_800_000_200))
        try repository.savePlan(repaired)
        let afterRepair = try repository.loadPlan(for: dateKey)
        #expect(afterRepair.warning == nil)
        #expect(afterRepair.plan == repaired)
    }

    @Test func throwsWhenMainCorruptWithoutUsableBackup() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)
        let plansDir = root.appendingPathComponent("plans", isDirectory: true)
        try FileManager.default.createDirectory(at: plansDir, withIntermediateDirectories: true)
        try Data("corrupted".utf8).write(to: plansDir.appendingPathComponent("\(dateKey).json"))

        #expect(throws: StoreError.self) {
            _ = try repository.loadPlan(for: dateKey)
        }
        #expect(throws: StoreError.self) {
            _ = try repository.updateStatus(date: dateKey, taskID: UUID(), status: .completed, at: Date())
        }
    }

    @Test func treatsHigherSchemaAsReadOnly() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let repository = FilePlanRepository(rootURL: root)
        let plansDir = root.appendingPathComponent("plans", isDirectory: true)
        try FileManager.default.createDirectory(at: plansDir, withIntermediateDirectories: true)
        let futurePlan = DailyPlan(schemaVersion: 9, date: dateKey, tasks: [Task(title: "未来任务", startMinute: 540, endMinute: 600)], savedAt: timestamp(1_800_000_000))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(futurePlan).write(to: plansDir.appendingPathComponent("\(dateKey).json"))

        let outcome = try repository.loadPlan(for: dateKey)
        #expect(outcome.isReadOnly)
        #expect(outcome.warning?.contains("schemaVersion 9") == true)
        #expect(outcome.warning?.contains("只读") == true)
        #expect(outcome.plan?.tasks.first?.title == "未来任务")

        #expect(throws: StoreError.unsupportedSchema(9)) {
            try repository.savePlan(samplePlan())
        }
        #expect(throws: StoreError.unsupportedSchema(9)) {
            _ = try repository.updateStatus(date: dateKey, taskID: UUID(), status: .completed, at: Date())
        }
        #expect(try repository.listDates() == [dateKey])
    }
}

@Suite struct EventLogAndSettingsTests {
    private func record(key: String, kind: EventKind = .start, recordedAt: Date = timestamp(1_800_000_000)) -> EventRecord {
        EventRecord(
            key: key,
            kind: kind,
            taskID: UUID(),
            date: dateKey,
            anchorMinute: 540,
            scheduledAt: recordedAt,
            state: .fired,
            recordedAt: recordedAt,
            reason: nil
        )
    }

    @Test func appendsDeduplicatesAndPersistsEventRecords() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let store = FileEventLogStore(rootURL: root)
        #expect(try store.records(for: dateKey).isEmpty)

        let recordA = record(key: "a", recordedAt: timestamp(1_800_000_010))
        let recordB = record(key: "b", kind: .prewrap, recordedAt: timestamp(1_800_000_020))
        try store.append([recordB, recordA], for: dateKey)
        #expect(try store.records(for: dateKey).map(\.key) == ["a", "b"])

        let duplicateA = record(key: "a", recordedAt: timestamp(1_800_000_030))
        let recordC = record(key: "c", kind: .end, recordedAt: timestamp(1_800_000_040))
        try store.append([duplicateA, recordC], for: dateKey)
        let records = try store.records(for: dateKey)
        #expect(records.map(\.key) == ["a", "b", "c"])
        #expect(records.first { $0.key == "a" }?.recordedAt == timestamp(1_800_000_010))

        let reloaded = try FileEventLogStore(rootURL: root).records(for: dateKey)
        #expect(reloaded == records)

        try store.append([], for: dateKey)
        #expect(try store.records(for: dateKey).count == 3)
    }

    @Test func rejectsFutureEventLogSchemaAndCorruption() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let eventsDir = root.appendingPathComponent("events", isDirectory: true)
        try FileManager.default.createDirectory(at: eventsDir, withIntermediateDirectories: true)
        let url = eventsDir.appendingPathComponent("\(dateKey).json")
        try Data("{\"schemaVersion\": 7, \"date\": \"\(dateKey)\", \"records\": []}".utf8).write(to: url)
        let store = FileEventLogStore(rootURL: root)
        #expect(throws: StoreError.unsupportedSchema(7)) {
            _ = try store.records(for: dateKey)
        }
        #expect(throws: StoreError.unsupportedSchema(7)) {
            try store.append([record(key: "x")], for: dateKey)
        }

        try Data("broken".utf8).write(to: url)
        #expect(throws: StoreError.self) {
            _ = try store.records(for: dateKey)
        }
    }

    @Test func settingsDefaultSaveAndLoad() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        let store = FileSettingsStore(rootURL: root)
        let defaults = store.loadSettings()
        #expect(defaults == Settings())
        #expect(defaults.remindersPaused == false)

        try store.saveSettings(Settings(remindersPaused: true, notificationPermissionAsked: true, soundEnabled: false))
        let reloaded = FileSettingsStore(rootURL: root).loadSettings()
        #expect(reloaded.remindersPaused)
        #expect(reloaded.notificationPermissionAsked)
        #expect(reloaded.soundEnabled == false)

        let legacy = "{\"schemaVersion\":1,\"remindersPaused\":true,\"notificationPermissionAsked\":false}"
        try Data(legacy.utf8).write(to: root.appendingPathComponent("settings.json"))
        let migrated = FileSettingsStore(rootURL: root).loadSettings()
        #expect(migrated.remindersPaused)
        #expect(migrated.notificationPermissionAsked == false)
        #expect(migrated.soundEnabled)

        try Data("corrupt".utf8).write(to: root.appendingPathComponent("settings.json"))
        #expect(store.loadSettings() == Settings())
        #expect(Settings().soundEnabled)
    }
}

@Suite struct SingleInstanceLockTests {
    @Test func secondInstanceFailsUntilFirstReleases() throws {
        let root = makeTempDir()
        defer { removeTempDir(root) }
        var first: SingleInstanceLock? = try SingleInstanceLock(directory: root)
        #expect(throws: StoreError.alreadyRunning) {
            _ = try SingleInstanceLock(directory: root)
        }
        first = nil
        let second = try? SingleInstanceLock(directory: root)
        #expect(second != nil)
        _ = second
    }
}
