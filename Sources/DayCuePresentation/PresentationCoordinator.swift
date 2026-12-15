import AppKit
import DayCueDomain
import QuartzCore

@MainActor
public final class PresentationCoordinator: NSObject, PromptPresenting {
    public var onStatusPicked: ((StatusPrompt, TaskStatus) -> Bool)?
    public var postLockedNotification: ((LockedNotificationRequest) -> Void)?
    public var soundPlayer: (any ReminderSoundPlaying)?
    public var soundsEnabledProvider: (() -> Bool)?

    private var fullscreenPanel: NonKeyPanel?
    private var fullscreenView: ReminderAnimationView?
    private var fullscreenTask: _Concurrency.Task<Void, Never>?
    private var fullscreenFollowUp: StatusPrompt?
    private var fullscreenGeneration = 0
    private var escapeMonitor: Any?

    private var hudPanel: NonKeyPanel?
    private var currentHUDView: HUDCardView?
    private var hudTask: _Concurrency.Task<Void, Never>?
    private var hudGeneration = 0

    public override init() {
        super.init()
    }

    // MARK: - PromptPresenting

    public func presentStart(_ prompt: StartPrompt, followedByStatus status: StatusPrompt?) {
        closeFullscreenNow(runFollowUp: false)
        dismissHUD()
        fullscreenGeneration += 1
        let generation = fullscreenGeneration
        fullscreenFollowUp = status

        guard let screen = ScreenLayout.targetScreen() else {
            fullscreenFollowUp = nil
            if let status {
                presentStatus(status)
            }
            return
        }

        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let panelFrame: NSRect
        let viewSize: NSSize
        if reduced {
            let width = min(720, max(320, screen.frame.width - 48))
            let height = min(420, max(240, screen.frame.height - 48))
            viewSize = NSSize(width: width, height: height)
            panelFrame = NSRect(
                x: screen.frame.midX - viewSize.width / 2,
                y: screen.frame.midY - viewSize.height / 2,
                width: viewSize.width,
                height: viewSize.height
            )
        } else {
            viewSize = screen.frame.size
            panelFrame = screen.frame
        }

        let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)) - 1)
        let panel = PanelFactory.makeNonActivatingPanel(level: level, size: viewSize)
        panel.setFrame(panelFrame, display: true)
        panel.hasShadow = reduced

        let view = ReminderAnimationView(
            frame: NSRect(origin: .zero, size: viewSize),
            prompt: prompt,
            reducedMotion: reduced
        )
        view.onClick = { [weak self] in
            self?.closeFullscreenEarly()
        }
        panel.contentView = view
        fullscreenPanel = panel
        fullscreenView = view
        playSound(.start)
        panel.alphaValue = reduced ? 0 : 1
        panel.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
        if reduced {
            NSAnimationContext.beginGrouping()
            NSAnimationContext.current.duration = Timing.reduceMotionFade
            panel.animator().alphaValue = 1
            NSAnimationContext.endGrouping()
        } else {
            view.startAnimationIfNeeded()
            installEscapeMonitor()
        }
        announce("开始提醒：\(prompt.title)，\(prompt.timeRangeText)", element: panel)

        let total = Timing.fullscreenDuration
        let fadeOut = reduced ? Timing.reduceMotionFade : Timing.fullscreenFadeOut
        let fadeStart = max(0, total - fadeOut)
        fullscreenTask?.cancel()
        fullscreenTask = _Concurrency.Task { [weak self] in
            do {
                try await _Concurrency.Task.sleep(nanoseconds: UInt64(fadeStart * 1_000_000_000))
            } catch {
                return
            }
            guard !_Concurrency.Task.isCancelled, let self, self.fullscreenGeneration == generation else { return }
            if let panel = self.fullscreenPanel {
                NSAnimationContext.beginGrouping()
                NSAnimationContext.current.duration = fadeOut
                panel.animator().alphaValue = 0
                NSAnimationContext.endGrouping()
            }
            do {
                try await _Concurrency.Task.sleep(nanoseconds: UInt64(fadeOut * 1_000_000_000))
            } catch {
                return
            }
            guard !_Concurrency.Task.isCancelled, self.fullscreenGeneration == generation else { return }
            self.finishFullscreen(runFollowUp: true)
        }
    }

    public func presentPrewrap(_ prompt: PrewrapPrompt) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let view = PrewrapCardView(prompt: prompt, duration: Timing.prewrapDuration, reducedMotion: reduced)
        view.onClick = { [weak self] in
            self?.dismissHUD()
        }
        showHUD(view: view, size: NSSize(width: 392, height: 56), autoDismiss: Timing.prewrapDuration, reduceMotion: reduced)
        playSound(.prewrap)
        view.startProgressAnimation()
        announce("「\(prompt.title)」还有 \(prompt.minutesRemaining) 分钟结束")
    }

    public func presentStatus(_ prompt: StatusPrompt) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let view = StatusCardView(prompt: prompt)
        view.onPick = { [weak self, weak view] status in
            guard let self else { return false }
            let success = self.onStatusPicked?(prompt, status) ?? false
            if success {
                self.showConfirmation(status)
                return true
            }
            if self.currentHUDView === view {
                self.hudTask?.cancel()
                self.hudTask = nil
                view?.showError("保存失败，请重试。")
            }
            return false
        }
        view.onClose = { [weak self] in
            self?.dismissHUD()
        }
        showHUD(view: view, size: NSSize(width: 348, height: 176), autoDismiss: Timing.statusPromptDuration, reduceMotion: reduced)
        playSound(.status)
        announce("状态确认：\(prompt.title)，\(prompt.timeRangeText)。已完成、未完成、跳过", element: hudPanel)
    }

    public func presentResumeCard(_ prompt: ResumePrompt) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let view = ResumeCardView(prompt: prompt)
        view.onClose = { [weak self] in
            self?.dismissHUD()
        }
        showHUD(view: view, size: NSSize(width: 348, height: 148), autoDismiss: Timing.resumeCardDuration, reduceMotion: reduced)
        playSound(.resume)
        announce("继续当前任务：\(prompt.title)，\(prompt.timeRangeText)", element: hudPanel)
    }

    public func presentLockedNotification(_ request: LockedNotificationRequest) {
        postLockedNotification?(request)
    }

    public func dismissAll() {
        fullscreenGeneration += 1
        hudGeneration += 1
        fullscreenTask?.cancel()
        fullscreenTask = nil
        hudTask?.cancel()
        hudTask = nil
        removeEscapeMonitor()
        fullscreenPanel?.orderOut(nil)
        fullscreenPanel = nil
        fullscreenView = nil
        fullscreenFollowUp = nil
        hudPanel?.orderOut(nil)
        hudPanel = nil
        currentHUDView = nil
        soundPlayer?.stop()
    }

    // MARK: - Fullscreen lifecycle

    private func closeFullscreenEarly() {
        finishFullscreen(runFollowUp: true)
    }

    private func finishFullscreen(runFollowUp: Bool) {
        fullscreenTask?.cancel()
        fullscreenTask = nil
        removeEscapeMonitor()
        fullscreenGeneration += 1
        fullscreenPanel?.orderOut(nil)
        fullscreenPanel = nil
        fullscreenView = nil
        let followUp = fullscreenFollowUp
        fullscreenFollowUp = nil
        if runFollowUp, let followUp {
            presentStatus(followUp)
        }
    }

    private func closeFullscreenNow(runFollowUp: Bool) {
        if fullscreenPanel != nil || fullscreenView != nil {
            finishFullscreen(runFollowUp: runFollowUp)
        }
    }

    private func installEscapeMonitor() {
        removeEscapeMonitor()
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, NSApp.isActive {
                self?.closeFullscreenEarly()
                return nil
            }
            return event
        }
    }

    private func removeEscapeMonitor() {
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
            self.escapeMonitor = nil
        }
    }

    // MARK: - HUD lifecycle

    private func showHUD(view: HUDCardView, size: NSSize, autoDismiss: TimeInterval, reduceMotion: Bool) {
        dismissHUD()
        hudGeneration += 1
        let generation = hudGeneration
        guard let screen = ScreenLayout.targetScreen() else { return }
        let visible = screen.visibleFrame
        let origin = NSPoint(
            x: visible.maxX - size.width - 16,
            y: visible.maxY - size.height - 16
        )
        let panel = PanelFactory.makeNonActivatingPanel(level: .floating, size: size)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.hasShadow = false
        panel.contentView = view
        hudPanel = panel
        currentHUDView = view
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = reduceMotion ? Timing.reduceMotionFade : 0.2
        NSAnimationContext.current.timingFunction = CAMediaTimingFunction(name: .easeOut)
        panel.animator().alphaValue = 1
        NSAnimationContext.endGrouping()
        scheduleHUDDismiss(after: autoDismiss, generation: generation)
    }

    private func scheduleHUDDismiss(after delay: TimeInterval, generation: Int) {
        hudTask?.cancel()
        hudTask = _Concurrency.Task { [weak self] in
            do {
                try await _Concurrency.Task.sleep(nanoseconds: UInt64(max(0, delay) * 1_000_000_000))
            } catch {
                return
            }
            guard !_Concurrency.Task.isCancelled, let self, self.hudGeneration == generation else { return }
            self.dismissHUD()
        }
    }

    private func dismissHUD() {
        hudGeneration += 1
        hudTask?.cancel()
        hudTask = nil
        hudPanel?.orderOut(nil)
        hudPanel = nil
        currentHUDView = nil
    }

    private func showConfirmation(_ status: TaskStatus) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let view = ConfirmationToastView(status: status)
        showHUD(
            view: view,
            size: NSSize(width: 232, height: 52),
            autoDismiss: Timing.statusConfirmationDuration,
            reduceMotion: reduced
        )
        playSound(.confirmation)
    }

    private func playSound(_ cue: ReminderSoundCue) {
        guard soundsEnabledProvider?() ?? true else { return }
        soundPlayer?.play(cue)
    }

    private func announce(_ message: String, element: Any? = nil) {
        let target: Any = element ?? (NSApp.mainWindow as Any? ?? NSApp as Any)
        let userInfo: [NSAccessibility.NotificationUserInfoKey: Any] = [
            .announcement: message,
            .priority: NSAccessibilityPriorityLevel.high.rawValue
        ]
        NSAccessibility.post(element: target, notification: .announcementRequested, userInfo: userInfo)
    }
}
