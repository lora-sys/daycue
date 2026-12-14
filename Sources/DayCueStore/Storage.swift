import DayCueDomain
import Darwin
import Foundation

public enum DayCuePaths {
    public static func defaultRoot() -> URL {
        if let override = ProcessInfo.processInfo.environment["DAYCUE_DATA_DIR"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("DayCue", isDirectory: true)
    }
}

enum JSONCoding {
    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func encode<T: Encodable>(_ value: T) throws -> Data {
        do {
            return try encoder().encode(value)
        } catch {
            throw StoreError.encoding(error.localizedDescription)
        }
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder().decode(type, from: data)
        } catch {
            throw StoreError.encoding(error.localizedDescription)
        }
    }
}

enum AtomicFile {
    static func write(_ data: Data, to url: URL) throws {
        let fm = FileManager.default
        let directory = url.deletingLastPathComponent()
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw StoreError.io(error.localizedDescription)
        }
        let temporary = directory.appendingPathComponent(".\(url.lastPathComponent).tmp-\(UUID().uuidString)")
        do {
            try data.write(to: temporary, options: [])
            if let handle = try? FileHandle(forWritingTo: temporary) {
                try handle.synchronize()
                try handle.close()
            }
            if fm.fileExists(atPath: url.path) {
                let existing = try? Data(contentsOf: url)
                let existingIsReadable = existing.flatMap { try? JSONSerialization.jsonObject(with: $0) } != nil
                if existingIsReadable {
                    let backup = url.appendingPathExtension("bak")
                    if fm.fileExists(atPath: backup.path) {
                        try fm.removeItem(at: backup)
                    }
                    try fm.copyItem(at: url, to: backup)
                }
            }
            if rename(temporary.path, url.path) != 0 {
                let code = errno
                throw StoreError.io(String(cString: strerror(code)))
            }
        } catch {
            try? fm.removeItem(at: temporary)
            if let storeError = error as? StoreError {
                throw storeError
            }
            throw StoreError.io(error.localizedDescription)
        }
    }

    static func read<T: Decodable>(_ type: T.Type, from url: URL) throws -> (value: T?, warning: String?) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else {
            return (nil, nil)
        }
        if let data = try? Data(contentsOf: url), let decoded = try? JSONCoding.decode(type, from: data) {
            return (decoded, nil)
        }
        let backup = url.appendingPathExtension("bak")
        if fm.fileExists(atPath: backup.path),
           let data = try? Data(contentsOf: backup),
           let decoded = try? JSONCoding.decode(type, from: data) {
            return (decoded, "主文件已损坏，已从备份恢复。")
        }
        throw StoreError.encoding("\(url.lastPathComponent) 无法解析，且没有可用备份。")
    }

    static func schemaVersion(at url: URL) -> Int? {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = object["schemaVersion"] as? Int else {
            return nil
        }
        return version
    }
}

public final class FilePlanRepository: PlanRepository, @unchecked Sendable {
    private let rootURL: URL
    private let clock = DayClock()

    public init(rootURL: URL = DayCuePaths.defaultRoot()) {
        self.rootURL = rootURL
    }

    public var dataDirectory: URL {
        rootURL
    }

    private var plansDirectory: URL {
        rootURL.appendingPathComponent("plans", isDirectory: true)
    }

    private func fileURL(for date: String) throws -> URL {
        guard clock.isValidDateKey(date) else {
            throw StoreError.invalidDate(date)
        }
        return plansDirectory.appendingPathComponent("\(date).json")
    }

    public func loadPlan(for date: String) throws -> PlanLoadOutcome {
        let url = try fileURL(for: date)
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else {
            return PlanLoadOutcome(plan: nil)
        }
        if let version = AtomicFile.schemaVersion(at: url), version > DailyPlan.currentSchemaVersion {
            let decoded = (try? Data(contentsOf: url)).flatMap { try? JSONCoding.decode(DailyPlan.self, from: $0) }
            return PlanLoadOutcome(
                plan: decoded,
                warning: "计划文件由更高版本创建（schemaVersion \(version)），当前版本只读。",
                isReadOnly: true
            )
        }
        let result = try AtomicFile.read(DailyPlan.self, from: url)
        guard var plan = result.value else {
            return PlanLoadOutcome(plan: nil)
        }
        if plan.schemaVersion > DailyPlan.currentSchemaVersion {
            return PlanLoadOutcome(
                plan: plan,
                warning: "计划文件由更高版本创建（schemaVersion \(plan.schemaVersion)），当前版本只读。",
                isReadOnly: true
            )
        }
        plan.date = date
        return PlanLoadOutcome(plan: plan, warning: result.warning, isReadOnly: false)
    }

    public func savePlan(_ plan: DailyPlan) throws {
        let url = try fileURL(for: plan.date)
        if let existingVersion = AtomicFile.schemaVersion(at: url), existingVersion > DailyPlan.currentSchemaVersion {
            throw StoreError.unsupportedSchema(existingVersion)
        }
        let data = try JSONCoding.encode(plan)
        try AtomicFile.write(data, to: url)
    }

    public func updateStatus(date: String, taskID: UUID, status: TaskStatus, at: Date) throws -> DailyPlan {
        let url = try fileURL(for: date)
        if let existingVersion = AtomicFile.schemaVersion(at: url), existingVersion > DailyPlan.currentSchemaVersion {
            throw StoreError.unsupportedSchema(existingVersion)
        }
        let outcome = try loadPlan(for: date)
        if outcome.isReadOnly {
            throw StoreError.readOnly(outcome.warning ?? "当前计划只读。")
        }
        guard var plan = outcome.plan else {
            throw StoreError.planNotFound(date)
        }
        guard let index = plan.tasks.firstIndex(where: { $0.id == taskID }) else {
            throw StoreError.taskNotFound
        }
        plan.tasks[index].status = status
        plan.tasks[index].confirmedAt = status == .pending ? nil : at
        plan.tasks[index].updatedAt = at
        plan.savedAt = at
        let data = try JSONCoding.encode(plan)
        try AtomicFile.write(data, to: url)
        return plan
    }

    public func listDates() throws -> [String] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: plansDirectory.path) else { return [] }
        let urls = try fm.contentsOfDirectory(at: plansDirectory, includingPropertiesForKeys: nil)
        var dates: [String] = []
        for url in urls where url.pathExtension == "json" {
            let name = url.deletingPathExtension().lastPathComponent
            if clock.isValidDateKey(name) {
                dates.append(name)
            }
        }
        return dates.sorted(by: >)
    }
}

public final class FileEventLogStore: EventLogStore, @unchecked Sendable {
    private let rootURL: URL
    private let clock = DayClock()

    public init(rootURL: URL = DayCuePaths.defaultRoot()) {
        self.rootURL = rootURL
    }

    private var eventsDirectory: URL {
        rootURL.appendingPathComponent("events", isDirectory: true)
    }

    private func fileURL(for date: String) throws -> URL {
        guard clock.isValidDateKey(date) else {
            throw StoreError.invalidDate(date)
        }
        return eventsDirectory.appendingPathComponent("\(date).json")
    }

    public func records(for date: String) throws -> [EventRecord] {
        let url = try fileURL(for: date)
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return [] }
        if let version = AtomicFile.schemaVersion(at: url), version > EventLogFile.currentSchemaVersion {
            throw StoreError.unsupportedSchema(version)
        }
        let result = try AtomicFile.read(EventLogFile.self, from: url)
        guard let file = result.value else { return [] }
        if file.schemaVersion > EventLogFile.currentSchemaVersion {
            throw StoreError.unsupportedSchema(file.schemaVersion)
        }
        return file.records
    }

    public func append(_ records: [EventRecord], for date: String) throws {
        guard !records.isEmpty else { return }
        let url = try fileURL(for: date)
        if let version = AtomicFile.schemaVersion(at: url), version > EventLogFile.currentSchemaVersion {
            throw StoreError.unsupportedSchema(version)
        }
        var existing = try self.records(for: date)
        var seen = Set(existing.map(\.key))
        for record in records where !seen.contains(record.key) {
            existing.append(record)
            seen.insert(record.key)
        }
        existing.sort { lhs, rhs in
            if lhs.recordedAt != rhs.recordedAt { return lhs.recordedAt < rhs.recordedAt }
            return lhs.key < rhs.key
        }
        let file = EventLogFile(date: date, records: existing)
        let data = try JSONCoding.encode(file)
        try AtomicFile.write(data, to: url)
    }
}

public final class FileSettingsStore: SettingsStore, @unchecked Sendable {
    private let rootURL: URL

    public init(rootURL: URL = DayCuePaths.defaultRoot()) {
        self.rootURL = rootURL
    }

    private var fileURL: URL {
        rootURL.appendingPathComponent("settings.json")
    }

    public func loadSettings() -> Settings {
        guard let data = try? Data(contentsOf: fileURL),
              let settings = try? JSONCoding.decode(Settings.self, from: data) else {
            return Settings()
        }
        if settings.schemaVersion > Settings.currentSchemaVersion {
            return Settings()
        }
        return settings
    }

    public func saveSettings(_ settings: Settings) throws {
        let data = try JSONCoding.encode(settings)
        try AtomicFile.write(data, to: fileURL)
    }
}

public final class SingleInstanceLock: @unchecked Sendable {
    private let fileDescriptor: Int32

    public init(directory: URL) throws {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw StoreError.io(error.localizedDescription)
        }
        let path = directory.appendingPathComponent(".lock").path
        let fd = open(path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else {
            throw StoreError.io("无法打开锁文件：\(String(cString: strerror(errno)))")
        }
        if flock(fd, LOCK_EX | LOCK_NB) != 0 {
            close(fd)
            throw StoreError.alreadyRunning
        }
        self.fileDescriptor = fd
    }

    deinit {
        flock(fileDescriptor, LOCK_UN)
        close(fileDescriptor)
    }
}
