import AppKit
import Carbon
import DayCueDomain
import DayCuePresentation
import DayCueScheduler
import DayCueStore
import DayCueUI
import UserNotifications

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let dataRoot: URL
    let repository: FilePlanRepository
    let eventLog: FileEventLogStore
    let settingsStore: FileSettingsStore
    let viewModel: AppViewModel
    let presenter: PresentationCoordinator
    let soundPlayer: ReminderSoundPlayer
    let notificationManager: NotificationManager
    let screenState: ScreenState
    let lockedFlag: LockedFlag
    let scheduler: SchedulerService

    private let instanceLock: SingleInstanceLock?
    private let menuBarPanel = MenuBarPlanPanelController()
    private var statusItem: NSStatusItem?
    private weak var mainWindow: NSWindow?
    private var closePromptActive = false
    private var terminationPromptActive = false
    private var pendingTermination = false
    private var initialVisibilityHandled = false
    private var launchedAtLogin = false
    private var loginItemErrorOverride: String?
    private var activityToken: NSObjectProtocol?
    private var observerTokens: [NSObjectProtocol] = []

    override init() {
        let root = DayCuePaths.defaultRoot()
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        dataRoot = root
        let repository = FilePlanRepository(rootURL: root)
        let eventLog = FileEventLogStore(rootURL: root)
        let settingsStore = FileSettingsStore(rootURL: root)
        self.repository = repository
        self.eventLog = eventLog
        self.settingsStore = settingsStore

        let lockedFlag = LockedFlag()
        self.lockedFlag = lockedFlag
        let screenState = ScreenState(flag: lockedFlag)
        self.screenState = screenState

        let notificationManager = NotificationManager()
        self.notificationManager = notificationManager

        let presenter = PresentationCoordinator()
        self.presenter = presenter

        let soundPlayer = ReminderSoundPlayer()
        self.soundPlayer = soundPlayer
        presenter.soundPlayer = soundPlayer
        presenter.soundsEnabledProvider = { [settingsStore] in
            settingsStore.loadSettings().soundEnabled
        }
        soundPlayer.onPlayback = { cue, started in
            AppLog.write("sound cue=\(cue.rawValue) started=\(started)")
        }

        let settings = settingsStore.loadSettings()
        let viewModel = AppViewModel(repository: repository)
        viewModel.remindersPaused = settings.remindersPaused
        viewModel.soundEnabled = settings.soundEnabled
        self.viewModel = viewModel

        self.scheduler = SchedulerService(
            planRepository: repository,
            eventLog: eventLog,
            settingsStore: settingsStore,
            presenter: presenter,
            isLocked: { [lockedFlag] in lockedFlag.get() },
            notificationsAuthorized: { [notificationManager] in await notificationManager.isAuthorized() }
        )
        self.instanceLock = try? SingleInstanceLock(directory: root)
        super.init()
        wireCallbacks()
    }

    private func wireCallbacks() {
        viewModel.onPlanSaved = { [weak self] plan in
            self?.handlePlanSaved(plan)
        }
        viewModel.onRequestNotificationPermission = { [weak self] in
            self?.requestNotificationPermissionIfNeeded()
        }
        viewModel.onSetPaused = { [weak self] paused in
            self?.setPaused(paused) ?? false
        }
        viewModel.onSetSoundEnabled = { [weak self] enabled in
            self?.setSoundEnabled(enabled) ?? false
        }
        viewModel.onPreviewSound = { [weak self] in
            self?.previewSound()
        }
        viewModel.onToggleLoginItem = { [weak self] enabled in
            self?.setLoginItem(enabled)
        }
        viewModel.onRefreshSystemState = { [weak self] in
            self?.refreshSystemState()
        }
        viewModel.onOpenNotificationSettings = { [weak self] in
            self?.openSystemNotificationSettings()
        }
        viewModel.onRevealDataDirectory = { [weak self] in
            guard let self else { return }
            NSWorkspace.shared.open(self.dataRoot)
        }
        viewModel.onStatusChanged = { [weak self] in
            self?.reconcileScheduler(.statusChanged)
        }
        presenter.onStatusPicked = { [weak self] prompt, status in
            self?.handleStatusPicked(prompt, status) ?? false
        }
        presenter.postLockedNotification = { [weak self] request in
            self?.notificationManager.postLockedNotification(request)
        }
        notificationManager.setActionHandler { [weak self] action in
            self?.handleNotificationAction(action)
        }
        screenState.onResume = { [weak self] reason in
            self?.reconcileScheduler(reason)
        }
        menuBarPanel.onOpenToday = { [weak self] in
            self?.showTodayFromMenu()
        }
        menuBarPanel.onOpenHistory = { [weak self] in
            self?.showHistoryFromMenu()
        }
        menuBarPanel.onTogglePause = { [weak self] in
            guard let self else { return }
            self.viewModel.requestPausedChange(!self.viewModel.remindersPaused)
            self.updateStatusItem()
        }
        menuBarPanel.onQuit = {
            NSApp.terminate(nil)
        }
    }

    // MARK: - Lifecycle

    func applicationWillFinishLaunching(_ notification: Notification) {
        launchedAtLogin = Self.isLoginItemLaunch()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if instanceLock == nil {
            let alert = NSAlert()
            alert.messageText = "DayCue 已在运行"
            alert.informativeText = "同一时间只能运行一个 DayCue。请从菜单栏或程序坞切换到已打开的窗口。"
            alert.addButton(withTitle: "好")
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        NSApp.setActivationPolicy(.regular)
        configureStatusItem()
        screenState.start()
        installObservers()
        activityToken = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .automaticTerminationDisabled, .suddenTerminationDisabled],
            reason: "DayCue 后台提醒调度"
        )
        viewModel.bootstrap()
        refreshSystemState()
        AppLog.write("launch dataRoot=\(dataRoot.path) launchedAtLogin=\(launchedAtLogin)")

        _Concurrency.Task { [scheduler] in
            await scheduler.start()
        }
        DispatchQueue.main.async { [weak self] in
            self?.configureExistingWindows()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        soundPlayer.stop()
        menuBarPanel.close()
        for token in observerTokens {
            NotificationCenter.default.removeObserver(token)
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        observerTokens.removeAll()
        if let activityToken {
            ProcessInfo.processInfo.endActivity(activityToken)
            self.activityToken = nil
        }
        AppLog.write("terminated")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    private static func isLoginItemLaunch() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        guard event.eventClass == AEEventClass(kCoreEventClass), event.eventID == AEEventID(kAEOpenApplication) else {
            return false
        }
        guard let prop = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData)) else { return false }
        return prop.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    private func installObservers() {
        let center = NotificationCenter.default
        observerTokens.append(contentsOf: [
            center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleBecameActive() }
            },
            center.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleDayChanged() }
            },
            center.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleClockChanged() }
            },
            center.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] _ in
                _Concurrency.Task { @MainActor in self?.handleClockChanged() }
            },
        ])
    }

    private func handleBecameActive() {
        configureExistingWindows()
        viewModel.refreshToday()
        refreshSystemState()
        reconcileScheduler(.manual)
    }

    private func handleDayChanged() {
        viewModel.refreshToday()
        reconcileScheduler(.dayChange)
    }

    private func handleClockChanged() {
        viewModel.refreshToday()
        reconcileScheduler(.clockChange)
    }

    // MARK: - Window

    private func configureExistingWindows() {
        if mainWindow != nil {
            return
        }
        guard let window = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) else {
            return
        }
        configure(window: window)
    }

    func configure(window: NSWindow) {
        if mainWindow !== window {
            mainWindow = window
            window.delegate = self
            window.isReleasedWhenClosed = false
            window.title = "DayCue 日序"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.backgroundColor = NSColor(srgbRed: 0.984, green: 0.965, blue: 0.933, alpha: 1)
            window.minSize = NSSize(width: 900, height: 620)
        }
        guard !initialVisibilityHandled else { return }
        initialVisibilityHandled = true
        DispatchQueue.main.async { [weak self, weak window] in
            guard let self, let window else { return }
            if self.launchedAtLogin {
                window.orderOut(nil)
                AppLog.write("launched at login; main window stays hidden")
            } else {
                self.showMainWindow()
            }
        }
    }

    func showMainWindow() {
        menuBarPanel.close()
        initialVisibilityHandled = true
        if mainWindow == nil {
            configureExistingWindows()
        }
        NSApp.activate()
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard sender === mainWindow, !pendingTermination else { return true }
        guard viewModel.isDirty else {
            DispatchQueue.main.async { sender.orderOut(nil) }
            return false
        }
        guard !closePromptActive else { return false }
        closePromptActive = true
        let alert = NSAlert()
        alert.messageText = "有未保存的修改"
        alert.informativeText = "今日计划还有未保存的修改。关闭窗口后 DayCue 会继续在后台运行并按时提醒。"
        alert.addButton(withTitle: "保存并关闭")
        alert.addButton(withTitle: "丢弃修改")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: sender) { [weak self] response in
            _Concurrency.Task { @MainActor in
                guard let self else { return }
                self.closePromptActive = false
                if response == .alertFirstButtonReturn {
                    if self.viewModel.saveToday() {
                        sender.orderOut(nil)
                    }
                } else if response == .alertSecondButtonReturn {
                    self.viewModel.discardTodayChanges()
                    sender.orderOut(nil)
                }
            }
        }
        return false
    }

    // MARK: - Quit

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        AppLog.write("should terminate pending=\(pendingTermination) promptActive=\(terminationPromptActive)")
        if pendingTermination {
            return .terminateNow
        }
        if terminationPromptActive {
            return .terminateCancel
        }
        terminationPromptActive = true
        _Concurrency.Task { [weak self] in
            guard let self else { return }
            let pending = await self.scheduler.pendingFutureEventCount()
            AppLog.write("quit pending future=\(pending) dirty=\(self.viewModel.isDirty)")
            await MainActor.run {
                self.presentQuitPrompt(pendingCount: pending)
            }
        }
        return .terminateLater
    }

    private func presentQuitPrompt(pendingCount: Int) {
        let dirty = viewModel.isDirty
        if pendingCount == 0 && !dirty {
            finishTermination()
            return
        }
        AppLog.write("quit prompt shown pending=\(pendingCount) dirty=\(dirty) windowVisible=\(mainWindow?.isVisible ?? false)")
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "退出 DayCue？"
        var parts: [String] = []
        if pendingCount > 0 {
            parts.append("退出后会停止后台提醒，今天还有 \(pendingCount) 个尚未触发的提醒不会提醒。")
        } else {
            parts.append("退出后会停止后台提醒与菜单栏入口。")
        }
        parts.append("已保存的计划和执行状态仍保存在本机。")
        if dirty {
            parts.append("今日计划还有未保存的修改，退出前要保存吗？")
        }
        alert.informativeText = parts.joined(separator: "\n")
        if dirty {
            alert.addButton(withTitle: "保存并退出")
            alert.addButton(withTitle: "不保存并退出")
            alert.addButton(withTitle: "取消")
        } else {
            alert.addButton(withTitle: "退出")
            alert.addButton(withTitle: "取消")
        }
        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            _Concurrency.Task { @MainActor in
                self?.handleQuitResponse(response, dirty: dirty)
            }
        }
        if let window = mainWindow, window.isVisible {
            alert.beginSheetModal(for: window, completionHandler: handler)
        } else {
            handler(alert.runModal())
        }
    }

    private func handleQuitResponse(_ response: NSApplication.ModalResponse, dirty: Bool) {
        terminationPromptActive = false
        let proceed: Bool
        if dirty {
            switch response {
            case .alertFirstButtonReturn:
                if viewModel.saveToday() {
                    proceed = true
                } else {
                    proceed = false
                    showMainWindow()
                }
            case .alertSecondButtonReturn:
                proceed = true
            default:
                proceed = false
            }
        } else {
            proceed = response == .alertFirstButtonReturn
        }
        AppLog.write("quit response=\(response.rawValue) proceed=\(proceed)")
        guard proceed else {
            NSApp.reply(toApplicationShouldTerminate: false)
            return
        }
        finishTermination()
    }

    private func finishTermination() {
        AppLog.write("finishing termination")
        _Concurrency.Task { [weak self] in
            guard let self else { return }
            await self.scheduler.stop()
            await MainActor.run {
                self.pendingTermination = true
                NSApp.reply(toApplicationShouldTerminate: true)
            }
        }
    }

    // MARK: - Menu bar

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = StatusIcon.image(paused: viewModel.remindersPaused)
        item.button?.toolTip = "DayCue 日序"
        item.button?.setAccessibilityLabel("DayCue 日序菜单栏入口")
        item.button?.target = self
        item.button?.action = #selector(togglePlanPopoverFromStatus)
        _ = item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
        updateStatusItem()
    }

    private func updateStatusItem() {
        let paused = viewModel.remindersPaused
        statusItem?.button?.image = StatusIcon.image(paused: paused)
        statusItem?.button?.toolTip = paused ? "DayCue 日序（提醒已暂停）" : "DayCue 日序"
        statusItem?.button?.setAccessibilityLabel(paused ? "DayCue 日序，提醒已暂停" : "DayCue 日序，提醒运行中")
    }

    @objc private func togglePlanPopoverFromStatus() {
        menuBarPanel.toggle(anchor: statusButtonScreenFrame()) { [weak self] in
            self?.makeMenuBarContent()
        }
    }

    private func statusButtonScreenFrame() -> NSRect? {
        guard let button = statusItem?.button, let window = button.window else { return nil }
        let rectInWindow = button.convert(button.bounds, to: nil)
        return window.convertToScreen(rectInWindow)
    }

    private func makeMenuBarContent() -> MenuBarPlanContent {
        let clock = DayClock()
        let now = Date()
        let key = clock.dateKey(for: now)
        let tasks: [Task]
        do {
            tasks = try repository.loadPlan(for: key).plan?.tasks ?? []
        } catch {
            AppLog.write("menu bar plan load failed: \(error.localizedDescription)")
            tasks = []
        }
        let entries = MenuBarPlanDigest.nearestEntries(from: tasks, atMinute: clock.minuteOfDay(for: now))
        return MenuBarPlanContent(
            dateLabel: DateDisplay.shortDate(forKey: key, clock: clock),
            totalCount: tasks.count,
            entries: entries,
            remindersPaused: viewModel.remindersPaused
        )
    }

    func showTodayFromMenu() {
        showMainWindow()
        viewModel.tab = .today
        viewModel.refreshToday()
    }

    func showHistoryFromMenu() {
        showMainWindow()
        viewModel.tab = .history
        viewModel.refreshHistory()
    }

    func saveTodayFromMenu() {
        guard viewModel.isDirty else { return }
        if viewModel.saveToday() {
            AppLog.write("plan saved via menu")
        }
    }

    func openSettingsFromMenu() {
        showMainWindow()
        viewModel.openSettings()
        refreshSystemState()
    }

    // MARK: - Plan, status, pause, login item

    private func handlePlanSaved(_ plan: DailyPlan) {
        AppLog.write("plan saved date=\(plan.date) tasks=\(plan.tasks.count)")
        reconcileScheduler(.planSaved)
    }

    private func handleStatusPicked(_ prompt: StatusPrompt, _ status: TaskStatus) -> Bool {
        do {
            _ = try repository.updateStatus(date: prompt.date, taskID: prompt.taskID, status: status, at: Date())
            AppLog.write("status saved date=\(prompt.date) status=\(status.rawValue) previous=\(prompt.isPreviousTask)")
            viewModel.refreshAfterExternalChange()
            reconcileScheduler(.statusChanged)
            return true
        } catch {
            AppLog.write("status save failed: \(error.localizedDescription)")
            return false
        }
    }

    private func handleNotificationAction(_ action: NotificationAction) {
        switch action {
        case .openMainWindow:
            showMainWindow()
        case .setStatus(let date, let taskID, let status):
            do {
                _ = try repository.updateStatus(date: date, taskID: taskID, status: status, at: Date())
                AppLog.write("notification status saved date=\(date) status=\(status.rawValue)")
                viewModel.refreshAfterExternalChange()
                reconcileScheduler(.notificationAction)
            } catch {
                AppLog.write("notification status failed: \(error.localizedDescription)")
                viewModel.refreshAfterExternalChange()
            }
        }
    }

    private func setPaused(_ paused: Bool) -> Bool {
        var settings = settingsStore.loadSettings()
        settings.remindersPaused = paused
        do {
            try settingsStore.saveSettings(settings)
        } catch {
            AppLog.write("pause setting save failed: \(error.localizedDescription)")
            return false
        }
        if paused {
            presenter.dismissAll()
        }
        updateStatusItem()
        AppLog.write("remindersPaused=\(paused)")
        reconcileScheduler(.pauseChanged)
        return true
    }

    private func setSoundEnabled(_ enabled: Bool) -> Bool {
        var settings = settingsStore.loadSettings()
        settings.soundEnabled = enabled
        do {
            try settingsStore.saveSettings(settings)
        } catch {
            AppLog.write("sound setting save failed: \(error.localizedDescription)")
            return false
        }
        if !enabled {
            soundPlayer.stop()
        }
        AppLog.write("soundEnabled=\(enabled)")
        return true
    }

    private func previewSound() {
        guard settingsStore.loadSettings().soundEnabled else {
            AppLog.write("sound preview ignored because sound is disabled")
            return
        }
        soundPlayer.play(.start)
        AppLog.write("sound preview cue=start")
    }

    private func setLoginItem(_ enabled: Bool) {
        loginItemErrorOverride = nil
        do {
            try LoginItemManager.setEnabled(enabled)
            AppLog.write("login item set enabled=\(enabled)")
        } catch {
            loginItemErrorOverride = "无法\(enabled ? "开启" : "关闭")登录自动启动：\(error.localizedDescription)"
            AppLog.write("login item failed: \(error.localizedDescription)")
        }
        refreshSystemState()
    }

    private func requestNotificationPermissionIfNeeded() {
        _Concurrency.Task { [weak self] in
            guard let self else { return }
            let state = await self.notificationManager.state()
            guard state.canRequest else {
                await MainActor.run { self.applyNotificationState(state) }
                return
            }
            let updated = await self.notificationManager.requestAuthorization()
            AppLog.write("notification permission requested result=\(updated.text)")
            await MainActor.run { self.applyNotificationState(updated) }
            await self.scheduler.reconcile(reason: .notificationAction)
        }
    }

    private func refreshSystemState() {
        _Concurrency.Task { [weak self] in
            guard let self else { return }
            let state = await self.notificationManager.state()
            await MainActor.run { self.applyNotificationState(state) }
        }
    }

    private func applyNotificationState(_ state: NotificationPermissionState) {
        let login = LoginItemManager.current()
        viewModel.applySystemState(
            notificationDenied: state.denied,
            notificationCanRequest: state.canRequest,
            notificationStatusText: state.text,
            loginItemOn: login.isOn,
            loginItemStatusText: login.text,
            loginItemError: loginItemErrorOverride,
            dataDirectoryPath: dataRoot.path
        )
        updateStatusItem()
    }

    private func openSystemNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") else { return }
        if !NSWorkspace.shared.open(url) {
            AppLog.write("failed to open notification settings")
        }
    }

    private func reconcileScheduler(_ reason: ReconcileReason) {
        _Concurrency.Task { [scheduler] in
            await scheduler.reconcile(reason: reason)
        }
    }
}
