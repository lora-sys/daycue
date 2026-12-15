import Combine
import DayCueDomain
import Foundation

public struct FocusTarget: Hashable, Sendable {
    public let taskID: UUID
    public let field: TaskField

    public init(taskID: UUID, field: TaskField) {
        self.taskID = taskID
        self.field = field
    }
}

public struct RolloverPrompt: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let oldDateKey: String
    public let newDateKey: String

    public init(oldDateKey: String, newDateKey: String) {
        self.oldDateKey = oldDateKey
        self.newDateKey = newDateKey
    }
}

public struct HistoryDateItem: Identifiable, Equatable, Sendable {
    public let date: String
    public let taskCount: Int
    public let label: String

    public var id: String { date }
}

@MainActor
public final class AppViewModel: ObservableObject {
    public enum Tab: String, Sendable {
        case today
        case history
    }

    @Published public var tab: Tab = .today
    @Published public var todayDateKey: String = ""
    @Published public var todayDrafts: [TaskDraft] = []
    @Published public var todayWarning: String?
    @Published public var todayReadOnly = false
    @Published public var rowErrors: [UUID: [TaskField: String]] = [:]
    @Published public var fieldErrors: Set<FocusTarget> = []
    @Published public var todaySaveError: String?
    @Published public var savedBannerVisible = false
    @Published public var isDirty = false
    @Published public var dirtyTaskIDs: Set<UUID> = []
    @Published public var focusTarget: FocusTarget?
    @Published public var rolloverPrompt: RolloverPrompt?
    @Published public var rolloverAlertPresented = false

    @Published public var historyItems: [HistoryDateItem] = []
    @Published public var selectedHistoryDate: String?
    @Published public var historyPlan: DailyPlan?
    @Published public var historyWarning: String?
    @Published public var historyReadOnly = false
    @Published public var historyError: String?
    @Published public var historyLoading = false

    @Published public var remindersPaused = false
    @Published public var soundEnabled = true
    @Published public var notificationDenied = false
    @Published public var notificationCanRequest = false
    @Published public var notificationStatusText = "尚未询问"
    @Published public var loginItemOn = false
    @Published public var loginItemStatusText = "未开启"
    @Published public var loginItemError: String?
    @Published public var settingsError: String?
    @Published public var isSettingsPresented = false
    @Published public var dataDirectoryPath = ""

    public var onPlanSaved: ((DailyPlan) -> Void)?
    public var onRequestNotificationPermission: (() -> Void)?
    public var onSetPaused: ((Bool) -> Bool)?
    public var onSetSoundEnabled: ((Bool) -> Bool)?
    public var onPreviewSound: (() -> Void)?
    public var onToggleLoginItem: ((Bool) -> Void)?
    public var onRefreshSystemState: (() -> Void)?
    public var onOpenNotificationSettings: (() -> Void)?
    public var onRevealDataDirectory: (() -> Void)?
    public var onStatusChanged: (() -> Void)?

    private let repository: any PlanRepository
    private let clock: DayClock
    private let now: () -> Date
    private var savedTasks: [Task] = []
    private var lastDrafts: [TaskDraft] = []
    private var bannerTask: _Concurrency.Task<Void, Never>?

    public init(
        repository: any PlanRepository,
        clock: DayClock = DayClock(),
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.clock = clock
        self.now = now
        let key = clock.dateKey(for: now())
        self.todayDateKey = key
        loadToday(dateKey: key)
        refreshHistory()
    }

    public func bootstrap() {
        refreshToday()
        refreshHistory()
        onRefreshSystemState?()
    }

    // MARK: - Today

    public var todayDateLabel: String {
        DateDisplay.shortDate(forKey: todayDateKey, clock: clock)
    }

    public var todayTaskCountLabel: String {
        "共 \(todayDrafts.count) 项"
    }

    public func draft(for id: UUID) -> TaskDraft? {
        todayDrafts.first(where: { $0.id == id })
    }

    public func refreshToday() {
        let key = clock.dateKey(for: now())
        guard key != todayDateKey else {
            reloadTodayFromDisk()
            return
        }
        if isDirty && !todayDrafts.isEmpty {
            rolloverPrompt = RolloverPrompt(oldDateKey: todayDateKey, newDateKey: key)
            rolloverAlertPresented = true
            return
        }
        switchToday(to: key)
    }

    public func resolveRolloverSave() {
        guard let prompt = rolloverPrompt else { return }
        rolloverPrompt = nil
        rolloverAlertPresented = false
        let outcome: PlanLoadOutcome
        do {
            outcome = try repository.loadPlan(for: prompt.oldDateKey)
        } catch {
            todaySaveError = "读取原日期计划失败：\(error.localizedDescription)"
            return
        }
        if outcome.isReadOnly {
            todaySaveError = outcome.warning ?? "原日期计划为只读，无法保存。"
            return
        }
        let existing = outcome.plan?.tasks ?? savedTasks
        switch PlanValidator.buildTasks(from: todayDrafts, existing: existing, now: now()) {
        case .failure(let failure):
            showValidationFailure(failure)
            todaySaveError = "草稿尚未保存：请先修正标记的问题。"
        case .success(let tasks):
            let plan = DailyPlan(date: prompt.oldDateKey, tasks: tasks, savedAt: now())
            do {
                try repository.savePlan(plan)
                onPlanSaved?(plan)
                switchToday(to: prompt.newDateKey)
            } catch {
                todaySaveError = "保存失败：\(error.localizedDescription)"
            }
        }
    }

    public func resolveRolloverDiscard() {
        guard let prompt = rolloverPrompt else { return }
        rolloverPrompt = nil
        rolloverAlertPresented = false
        switchToday(to: prompt.newDateKey)
    }

    public func deferRollover() {
        rolloverPrompt = nil
        rolloverAlertPresented = false
    }

    public func rolloverMessage(for prompt: RolloverPrompt) -> String {
        let old = DateDisplay.shortDate(forKey: prompt.oldDateKey, clock: clock)
        let new = DateDisplay.shortDate(forKey: prompt.newDateKey, clock: clock)
        return "\(old) 还有未保存的修改。保存到原日期，或丢弃草稿后切换到 \(new)。"
    }

    private func switchToday(to key: String) {
        todayDateKey = key
        loadToday(dateKey: key)
        refreshHistory()
    }

    private func loadToday(dateKey: String) {
        var loadedTasks: [Task] = []
        var warning: String?
        var readOnly = false
        do {
            let outcome = try repository.loadPlan(for: dateKey)
            loadedTasks = outcome.plan?.tasks ?? []
            warning = outcome.warning
            readOnly = outcome.isReadOnly
        } catch {
            todaySaveError = "读取今日计划失败：\(error.localizedDescription)"
        }
        savedTasks = loadedTasks
        todayDrafts = loadedTasks.map(TaskDraft.init(task:))
        lastDrafts = todayDrafts
        todayWarning = warning
        todayReadOnly = readOnly
        rowErrors = [:]
        fieldErrors = []
        isDirty = false
        dirtyTaskIDs = []
        savedBannerVisible = false
        focusTarget = nil
    }

    public func reloadTodayFromDisk() {
        let outcome: PlanLoadOutcome
        do {
            outcome = try repository.loadPlan(for: todayDateKey)
        } catch {
            todaySaveError = "读取今日计划失败：\(error.localizedDescription)"
            return
        }
        savedTasks = outcome.plan?.tasks ?? []
        todayWarning = outcome.warning
        todayReadOnly = outcome.isReadOnly
        if !isDirty {
            todayDrafts = savedTasks.map(TaskDraft.init(task:))
            lastDrafts = todayDrafts
            rowErrors = [:]
            fieldErrors = []
        }
    }

    public func updateDraftTitle(id: UUID, text: String) {
        mutateDraft(id: id) { $0.title = text }
    }

    public func updateDraftStart(id: UUID, text: String) {
        mutateDraft(id: id) { $0.startText = text }
    }

    public func updateDraftEnd(id: UUID, text: String) {
        mutateDraft(id: id) { $0.endText = text }
    }

    private func mutateDraft(id: UUID, _ body: (inout TaskDraft) -> Void) {
        guard !todayReadOnly, let index = todayDrafts.firstIndex(where: { $0.id == id }) else { return }
        body(&todayDrafts[index])
        syncDraftState()
    }

    public func addTask() {
        guard !todayReadOnly else { return }
        let (startMinute, endMinute) = defaultNewTaskRange()
        let draft = TaskDraft(
            id: UUID(),
            title: "",
            startText: TimeText.format(minute: startMinute),
            endText: TimeText.format(minute: endMinute)
        )
        todayDrafts.append(draft)
        syncDraftState()
        focusTarget = FocusTarget(taskID: draft.id, field: .start)
    }

    private func defaultNewTaskRange() -> (Int, Int) {
        if let last = todayDrafts.last, let lastEnd = TimeText.parse(last.endText), lastEnd > 0, lastEnd < 1440 {
            let start = lastEnd
            let end = min(start + 60, 1440)
            return (start, end)
        }
        let current = clock.minuteOfDay(for: now())
        let rounded = min(((current + 59) / 60) * 60, 23 * 60)
        return (rounded, min(rounded + 60, 1440))
    }

    public func deleteTask(id: UUID) {
        guard !todayReadOnly else { return }
        todayDrafts.removeAll(where: { $0.id == id })
        rowErrors[id] = nil
        fieldErrors = fieldErrors.filter { $0.taskID != id }
        syncDraftState()
    }

    public func syncDraftState() {
        let previous = Dictionary(uniqueKeysWithValues: lastDrafts.map { ($0.id, $0) })
        var changedIDs: Set<UUID> = []
        for draft in todayDrafts where previous[draft.id] != draft {
            changedIDs.insert(draft.id)
        }
        for id in changedIDs {
            rowErrors[id] = nil
            fieldErrors = fieldErrors.filter { $0.taskID != id }
        }
        if todaySaveError != nil {
            todaySaveError = nil
        }
        lastDrafts = todayDrafts
        recomputeDirty()
    }

    private func recomputeDirty() {
        let savedDrafts = savedTasks.map(TaskDraft.init(task:))
        isDirty = todayDrafts != savedDrafts
        let savedByID = Dictionary(uniqueKeysWithValues: savedDrafts.map { ($0.id, $0) })
        dirtyTaskIDs = Set(todayDrafts.filter { savedByID[$0.id] != $0 }.map(\.id))
    }

    public func consumeFocusTarget() {
        focusTarget = nil
    }

    private func showValidationFailure(_ failure: ValidationFailure) {
        var rows: [UUID: [TaskField: String]] = [:]
        var fields: Set<FocusTarget> = []
        for issue in failure.issues {
            rows[issue.taskID, default: [:]][issue.field] = issue.message
            fields.insert(FocusTarget(taskID: issue.taskID, field: issue.field))
        }
        rowErrors = rows
        fieldErrors = fields
        if let first = failure.issues.first {
            focusTarget = FocusTarget(taskID: first.taskID, field: first.field)
        }
    }

    @discardableResult
    public func saveToday() -> Bool {
        guard !todayReadOnly else {
            todaySaveError = todayWarning ?? "当前计划为只读，无法保存。"
            return false
        }
        let currentKey = clock.dateKey(for: now())
        guard currentKey == todayDateKey else {
            refreshToday()
            return false
        }
        let existing: [Task]
        do {
            let outcome = try repository.loadPlan(for: todayDateKey)
            if outcome.isReadOnly {
                todayReadOnly = true
                todayWarning = outcome.warning
                todaySaveError = outcome.warning ?? "当前计划为只读，无法保存。"
                return false
            }
            existing = outcome.plan?.tasks ?? savedTasks
        } catch {
            todaySaveError = "读取已有计划失败：\(error.localizedDescription)"
            return false
        }
        switch PlanValidator.buildTasks(from: todayDrafts, existing: existing, now: now()) {
        case .failure(let failure):
            showValidationFailure(failure)
            todaySaveError = "计划尚未保存：请修正标记的问题。"
            return false
        case .success(let tasks):
            let plan = DailyPlan(date: todayDateKey, tasks: tasks, savedAt: now())
            do {
                try repository.savePlan(plan)
            } catch {
                todaySaveError = "保存失败：\(error.localizedDescription)"
                return false
            }
            savedTasks = plan.tasks
            todayDrafts = plan.tasks.map(TaskDraft.init(task:))
            lastDrafts = todayDrafts
            rowErrors = [:]
            fieldErrors = []
            todaySaveError = nil
            todayWarning = nil
            todayReadOnly = false
            isDirty = false
            dirtyTaskIDs = []
            focusTarget = nil
            showSavedBanner()
            refreshHistory()
            onPlanSaved?(plan)
            onRequestNotificationPermission?()
            return true
        }
    }

    private func showSavedBanner() {
        bannerTask?.cancel()
        savedBannerVisible = true
        bannerTask = _Concurrency.Task { [weak self] in
            let nanos = UInt64(Timing.savedBannerDuration * 1_000_000_000)
            try? await _Concurrency.Task.sleep(nanoseconds: nanos)
            guard !_Concurrency.Task.isCancelled else { return }
            self?.savedBannerVisible = false
        }
    }

    public func discardTodayChanges() {
        loadToday(dateKey: todayDateKey)
    }

    public func refreshAfterExternalChange() {
        reloadTodayFromDisk()
        if tab == .history {
            refreshHistory()
        } else {
            refreshHistorySelectionIfNeeded()
        }
    }

    // MARK: - History

    public func refreshHistory() {
        let dates: [String]
        do {
            dates = try repository.listDates()
        } catch {
            historyError = "读取历史记录失败：\(error.localizedDescription)"
            historyItems = []
            return
        }
        var items: [HistoryDateItem] = []
        for date in dates {
            let count: Int
            if let outcome = try? repository.loadPlan(for: date) {
                count = outcome.plan?.tasks.count ?? 0
            } else {
                count = 0
            }
            items.append(HistoryDateItem(date: date, taskCount: count, label: historyLabel(for: date)))
        }
        historyItems = items
        let previousSelection = selectedHistoryDate
        if let previousSelection, dates.contains(previousSelection), tab == .history {
            selectedHistoryDate = previousSelection
        } else if dates.contains(todayDateKey) {
            selectedHistoryDate = todayDateKey
        } else {
            selectedHistoryDate = dates.first
        }
        loadHistoryPlan()
    }

    private func refreshHistorySelectionIfNeeded() {
        let dates = (try? repository.listDates()) ?? []
        var items: [HistoryDateItem] = []
        for date in dates {
            let count = (try? repository.loadPlan(for: date))?.plan?.tasks.count ?? 0
            items.append(HistoryDateItem(date: date, taskCount: count, label: historyLabel(for: date)))
        }
        historyItems = items
        if let selected = selectedHistoryDate, dates.contains(selected) {
            loadHistoryPlan()
        } else {
            selectedHistoryDate = dates.contains(todayDateKey) ? todayDateKey : dates.first
            loadHistoryPlan()
        }
    }

    private func historyLabel(for date: String) -> String {
        DateDisplay.shortDate(forKey: date, clock: clock)
    }

    public func selectHistoryDate(_ date: String) {
        selectedHistoryDate = date
        loadHistoryPlan()
    }

    private func loadHistoryPlan() {
        historyError = nil
        guard let date = selectedHistoryDate else {
            historyPlan = nil
            historyWarning = nil
            historyReadOnly = false
            return
        }
        do {
            let outcome = try repository.loadPlan(for: date)
            historyPlan = outcome.plan
            historyWarning = outcome.warning
            historyReadOnly = outcome.isReadOnly
        } catch {
            historyPlan = nil
            historyWarning = nil
            historyReadOnly = false
            historyError = "读取该日期计划失败：\(error.localizedDescription)"
        }
    }

    public var selectedHistoryLabel: String {
        guard let date = selectedHistoryDate else { return "" }
        return DateDisplay.shortDate(forKey: date, clock: clock)
    }

    public func updateHistoryStatus(taskID: UUID, status: TaskStatus) {
        guard let date = selectedHistoryDate else { return }
        do {
            let updated = try repository.updateStatus(date: date, taskID: taskID, status: status, at: now())
            historyPlan = updated
            historyError = nil
            if date == todayDateKey {
                reloadTodayFromDisk()
                onStatusChanged?()
            }
        } catch {
            historyError = "状态没有保存成功，请重试。"
        }
    }

    // MARK: - Settings & system state

    public func openSettings() {
        isSettingsPresented = true
    }

    public func requestPausedChange(_ paused: Bool) {
        settingsError = nil
        if onSetPaused?(paused) == true {
            remindersPaused = paused
        } else {
            settingsError = "暂停设置没有保存成功，请重试。"
        }
    }

    public func requestSoundEnabledChange(_ enabled: Bool) {
        settingsError = nil
        if onSetSoundEnabled?(enabled) == true {
            soundEnabled = enabled
        } else {
            settingsError = "音效设置没有保存成功，请重试。"
        }
    }

    public func previewSound() {
        onPreviewSound?()
    }

    public func requestLoginItemChange(_ enabled: Bool) {
        loginItemError = nil
        onToggleLoginItem?(enabled)
    }

    public func requestNotificationPermission() {
        onRequestNotificationPermission?()
    }

    public func refreshSystemState() {
        onRefreshSystemState?()
    }

    public func openNotificationSettings() {
        onOpenNotificationSettings?()
    }

    public func revealDataDirectory() {
        onRevealDataDirectory?()
    }

    public func applySystemState(
        notificationDenied: Bool,
        notificationCanRequest: Bool,
        notificationStatusText: String,
        loginItemOn: Bool,
        loginItemStatusText: String,
        loginItemError: String?,
        dataDirectoryPath: String
    ) {
        self.notificationDenied = notificationDenied
        self.notificationCanRequest = notificationCanRequest
        self.notificationStatusText = notificationStatusText
        self.loginItemOn = loginItemOn
        self.loginItemStatusText = loginItemStatusText
        self.loginItemError = loginItemError
        self.dataDirectoryPath = dataDirectoryPath
    }
}
