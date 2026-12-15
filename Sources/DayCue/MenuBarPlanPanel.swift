import AppKit
import DayCueDomain
import DayCuePresentation

struct MenuBarPlanContent {
    let dateLabel: String
    let totalCount: Int
    let entries: [MenuBarPlanEntry]
    let remindersPaused: Bool
}

@MainActor
final class MenuBarPlanPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class MenuBarPlanPanelController {
    var onOpenToday: (() -> Void)?
    var onOpenHistory: (() -> Void)?
    var onTogglePause: (() -> Void)?
    var onQuit: (() -> Void)?

    private var panel: MenuBarPlanPanel?
    private var anchorFrame: NSRect?
    private var eventMonitors: [Any] = []
    private var observers: [NSObjectProtocol] = []

    var isShown: Bool { panel != nil }

    func toggle(anchor: NSRect?, content makeContent: () -> MenuBarPlanContent?) {
        if isShown {
            close()
            return
        }
        guard let anchor, let content = makeContent() else { return }
        show(anchor: anchor, content: content)
    }

    func close() {
        if panel != nil { AppLog.write("menu bar panel closed") }
        removeEventMonitors()
        removeObservers()
        panel?.orderOut(nil)
        panel = nil
        anchorFrame = nil
    }

    private func show(anchor: NSRect, content: MenuBarPlanContent) {
        let cardSize = NSSize(
            width: MenuBarPlanCardView.width,
            height: MenuBarPlanCardView.height(forRowCount: content.entries.count)
        )
        let margin: CGFloat = 14
        let panelSize = NSSize(width: cardSize.width + margin * 2, height: cardSize.height + margin * 2)

        let panel = MenuBarPlanPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "DayCue 今日计划"
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.isMovable = false

        let container = NSView(frame: NSRect(origin: .zero, size: panelSize))
        container.wantsLayer = true
        container.layer?.masksToBounds = false
        let card = MenuBarPlanCardView(frame: NSRect(origin: .zero, size: cardSize), content: content)
        card.frame = NSRect(x: margin, y: margin, width: cardSize.width, height: cardSize.height)
        card.onOpenToday = { [weak self] in
            self?.close()
            self?.onOpenToday?()
        }
        card.onOpenHistory = { [weak self] in
            self?.close()
            self?.onOpenHistory?()
        }
        card.onTogglePause = { [weak self] in
            self?.close()
            self?.onTogglePause?()
        }
        card.onQuit = { [weak self] in
            self?.close()
            self?.onQuit?()
        }
        container.addSubview(card)
        panel.contentView = container

        let screen = NSScreen.screens.first(where: { $0.frame.intersects(anchor) }) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let cardTop = anchor.minY - 6
        var originX = anchor.midX - cardSize.width / 2 - margin
        originX = max(visible.minX + 4, min(originX, visible.maxX - panelSize.width - 4))
        var originY = cardTop - cardSize.height - margin
        originY = max(visible.minY + 4, originY)
        panel.setFrame(NSRect(x: originX, y: originY, width: panelSize.width, height: panelSize.height), display: false)
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.alphaValue = 1
            panel.orderFrontRegardless()
        } else {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
            }
        }

        self.panel = panel
        anchorFrame = anchor
        installDismissHandling()
        AppLog.write("menu bar panel shown entries=\(content.entries.count) origin=\(originX),\(originY) size=\(panelSize.width)x\(panelSize.height)")
    }

    private func installDismissHandling() {
        let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            _Concurrency.Task { @MainActor in self?.handlePointerDown() }
        }
        if let global {
            eventMonitors.append(global)
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            _Concurrency.Task { @MainActor in self?.handlePointerDown() }
            return event
        }
        if let local {
            eventMonitors.append(local)
        }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            _Concurrency.Task { @MainActor in self?.close() }
        })
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            _Concurrency.Task { @MainActor in self?.close() }
        })
    }

    private func handlePointerDown() {
        guard let panel else { return }
        let mouse = NSEvent.mouseLocation
        if panel.frame.contains(mouse) { return }
        if let anchorFrame, anchorFrame.contains(mouse) { return }
        AppLog.write("menu bar panel dismiss pointer=\(mouse) anchor=\(String(describing: anchorFrame)) frame=\(panel.frame)")
        close()
    }

    private func removeEventMonitors() {
        for monitor in eventMonitors {
            NSEvent.removeMonitor(monitor)
        }
        eventMonitors.removeAll()
    }

    private func removeObservers() {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers.removeAll()
    }
}

@MainActor
private final class MenuBarActionButton: NSButton {
    var onClick: (() -> Void)?
    private var hoverTrackingArea: NSTrackingArea?

    init(title: String, color: NSColor, onClick: @escaping () -> Void) {
        self.onClick = onClick
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        wantsLayer = true
        layer?.cornerRadius = 8
        attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
                .foregroundColor: color
            ]
        )
        target = self
        action = #selector(fire)
        setAccessibilityLabel(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            layer?.backgroundColor = NSColor(srgbHex: 0xFFFFFF, alpha: 0.52).cgColor
        }
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    override func mouseDown(with event: NSEvent) {
        layer?.backgroundColor = NSColor(srgbHex: 0xF3DFCC, alpha: 0.85).cgColor
        super.mouseDown(with: event)
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @objc private func fire() {
        onClick?()
    }
}

@MainActor
private final class MenuBarPlanCardView: NSView {
    static let width: CGFloat = 348
    private static let headerHeight: CGFloat = 50
    private static let rowHeight: CGFloat = 52
    private static let emptyHeight: CGFloat = 74
    private static let footerHeight: CGFloat = 44

    var onOpenToday: (() -> Void)?
    var onOpenHistory: (() -> Void)?
    var onTogglePause: (() -> Void)?
    var onQuit: (() -> Void)?

    private let backdrop = GlassBackdropView(
        cornerRadius: 16,
        shadowOpacity: 0.24,
        shadowRadius: 18,
        shadowOffset: CGSize(width: 0, height: -5)
    )
    private let content: MenuBarPlanContent

    static func height(forRowCount count: Int) -> CGFloat {
        let body = count == 0 ? emptyHeight : CGFloat(count) * rowHeight
        return headerHeight + body + footerHeight
    }

    override var isFlipped: Bool { true }

    init(frame frameRect: NSRect, content: MenuBarPlanContent) {
        self.content = content
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        backdrop.frame = bounds
        backdrop.autoresizingMask = [.width, .height]
        addSubview(backdrop, positioned: .below, relativeTo: nil)
        buildContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildContent() {
        let width = Self.width
        let leftInset: CGFloat = 16
        let rightInset: CGFloat = 16

        addLabel(
            "今日计划",
            frame: NSRect(x: leftInset, y: 15, width: 64, height: 20),
            font: .systemFont(ofSize: 15, weight: .semibold),
            color: NSColor(srgbHex: 0x3B2A2A)
        )
        addLabel(
            content.remindersPaused ? "共 \(content.totalCount) 项 · 已暂停" : "共 \(content.totalCount) 项",
            frame: NSRect(x: leftInset + 66, y: 17, width: 142, height: 16),
            font: .systemFont(ofSize: 12, weight: content.remindersPaused ? .semibold : .regular),
            color: content.remindersPaused ? NSColor(srgbHex: 0xD9621A) : NSColor(srgbHex: 0xA18C80)
        )
        let dateLabel = addLabel(
            content.dateLabel,
            frame: NSRect(x: width - rightInset - 110, y: 17, width: 110, height: 16),
            font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular),
            color: NSColor(srgbHex: 0x8A7166)
        )
        dateLabel.alignment = .right
        addSeparator(y: Self.headerHeight, width: width)

        if content.entries.isEmpty {
            let emptyLabel = addLabel(
                "今天还没有安排任务",
                frame: NSRect(x: leftInset, y: Self.headerHeight + 28, width: width - leftInset - rightInset, height: 18),
                font: .systemFont(ofSize: 13, weight: .regular),
                color: NSColor(srgbHex: 0x8A7166)
            )
            emptyLabel.alignment = .center
        } else {
            for (index, entry) in content.entries.enumerated() {
                let rowY = Self.headerHeight + CGFloat(index) * Self.rowHeight
                buildRow(entry: entry, rowY: rowY, index: index)
                if index < content.entries.count - 1 {
                    addSeparator(y: rowY + Self.rowHeight, width: width)
                }
            }
        }

        let footerTop = Self.height(forRowCount: content.entries.count) - Self.footerHeight
        addSeparator(y: footerTop, width: width)
        let buttons: [(String, NSColor, () -> Void)] = [
            ("今日计划", NSColor(srgbHex: 0xD96B22), { [weak self] in self?.onOpenToday?() }),
            ("历史记录", NSColor(srgbHex: 0x6F5D55), { [weak self] in self?.onOpenHistory?() }),
            (content.remindersPaused ? "恢复提醒" : "暂停提醒", content.remindersPaused ? NSColor(srgbHex: 0xD96B22) : NSColor(srgbHex: 0x6F5D55), { [weak self] in self?.onTogglePause?() }),
            ("退出", NSColor(srgbHex: 0x6F5D55), { [weak self] in self?.onQuit?() })
        ]
        let buttonInset: CGFloat = 10
        let gap: CGFloat = 4
        let buttonWidth = (width - buttonInset * 2 - gap * 3) / 4
        for (index, spec) in buttons.enumerated() {
            let button = MenuBarActionButton(title: spec.0, color: spec.1, onClick: spec.2)
            button.frame = NSRect(
                x: buttonInset + CGFloat(index) * (buttonWidth + gap),
                y: footerTop + 8,
                width: buttonWidth,
                height: 28
            )
            addSubview(button)
        }

        setAccessibilityLabel("今日计划")
    }

    private func buildRow(entry: MenuBarPlanEntry, rowY: CGFloat, index: Int) {
        let width = Self.width
        let leftInset: CGFloat = 16
        let rightInset: CGFloat = 16
        let badgeWidth: CGFloat = 56
        let isCurrent = entry.phase == .current

        if isCurrent {
            let highlight = NSView(frame: NSRect(x: 8, y: rowY + 4, width: width - 16, height: Self.rowHeight - 8))
            highlight.wantsLayer = true
            highlight.layer?.cornerRadius = 11
            highlight.layer?.masksToBounds = true
            let gradient = CAGradientLayer()
            gradient.frame = highlight.bounds
            gradient.colors = [
                NSColor(srgbHex: 0xFFF4E8, alpha: 0.94).cgColor,
                NSColor(srgbHex: 0xFFE6D0, alpha: 0.72).cgColor
            ]
            gradient.startPoint = CGPoint(x: 0, y: 1)
            gradient.endPoint = CGPoint(x: 1, y: 0)
            highlight.layer?.addSublayer(gradient)
            highlight.layer?.borderWidth = 1
            highlight.layer?.borderColor = NSColor(srgbHex: 0xFF8A3D, alpha: 0.28).cgColor
            addSubview(highlight)
            let accent = NSView(frame: NSRect(x: 8, y: rowY + 14, width: 3, height: Self.rowHeight - 28))
            accent.wantsLayer = true
            accent.layer?.cornerRadius = 1.5
            accent.layer?.backgroundColor = NSColor(srgbHex: 0xFF8A3D).cgColor
            addSubview(accent)
        }

        let titleColor = entry.phase == .ended && entry.task.status == .pending
            ? NSColor(srgbHex: 0x7C6A60)
            : NSColor(srgbHex: 0x3B2A2A)
        let titleLabel = addLabel(
            entry.task.title,
            frame: NSRect(x: leftInset, y: rowY + 8, width: width - leftInset - rightInset - badgeWidth - 8, height: 20),
            font: NSFont.systemFont(ofSize: 14, weight: isCurrent ? .semibold : .medium),
            color: titleColor
        )
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setAccessibilityLabel("\(entry.task.title)，\(entry.task.timeRangeText)，\(entry.badgeText)")

        let timeLabel = addLabel(
            entry.task.timeRangeText,
            frame: NSRect(x: leftInset, y: rowY + 28, width: width - leftInset - rightInset, height: 16),
            font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular),
            color: NSColor(srgbHex: 0x8A7166)
        )
        timeLabel.setAccessibilityElement(false)

        let badgeLabel = addLabel(
            entry.badgeText,
            frame: NSRect(x: width - rightInset - badgeWidth, y: rowY + 10, width: badgeWidth, height: 16),
            font: NSFont.systemFont(ofSize: 12, weight: .medium),
            color: badgeColor(for: entry)
        )
        badgeLabel.alignment = .right
        badgeLabel.setAccessibilityElement(false)
    }

    private func badgeColor(for entry: MenuBarPlanEntry) -> NSColor {
        if entry.task.status != .pending {
            switch entry.task.status {
            case .completed: return NSColor(srgbHex: 0x3F8A5A)
            case .incomplete: return NSColor(srgbHex: 0xB4533A)
            case .skipped: return NSColor(srgbHex: 0x7C6A60)
            case .pending: break
            }
        }
        switch entry.phase {
        case .current: return NSColor(srgbHex: 0xD96B22)
        case .upcoming, .ended: return NSColor(srgbHex: 0x8A7166)
        }
    }

    @discardableResult
    private func addLabel(_ text: String, frame: NSRect, font: NSFont, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.isEditable = false
        label.isSelectable = false
        label.isBordered = false
        label.drawsBackground = false
        label.maximumNumberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.frame = frame
        label.attributedStringValue = NSAttributedString(
            string: text,
            attributes: [
                .font: font,
                .foregroundColor: color
            ]
        )
        addSubview(label)
        return label
    }

    private func addSeparator(y: CGFloat, width: CGFloat) {
        let line = NSView(frame: NSRect(x: 16, y: y, width: width - 32, height: 1))
        line.wantsLayer = true
        line.layer?.backgroundColor = NSColor(srgbHex: 0xF3E2D4).cgColor
        addSubview(line)
    }
}

private extension NSColor {
    convenience init(srgbHex hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}
