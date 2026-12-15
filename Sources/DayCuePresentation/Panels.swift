import AppKit

final class NonKeyPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

class FirstMouseButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class HoverButton: FirstMouseButton {
    var normalBackground: NSColor = .clear { didSet { applyState() } }
    var hoverBackground: NSColor = .clear { didSet { applyState() } }
    var pressedBackground: NSColor = .clear { didSet { applyState() } }
    var normalBorder: NSColor = .clear { didSet { applyState() } }
    var hoverBorder: NSColor = .clear { didSet { applyState() } }
    var hoverCornerRadius: CGFloat = 8 { didSet { layer?.cornerRadius = hoverCornerRadius } }

    private var hovering = false
    private var pressing = false
    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = hoverCornerRadius
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        applyState()
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        pressing = false
        applyState()
    }

    override func mouseDown(with event: NSEvent) {
        pressing = true
        applyState()
        super.mouseDown(with: event)
        pressing = false
        applyState()
    }

    func refreshAppearance() {
        applyState()
    }

    private func applyState() {
        guard wantsLayer else { return }
        let background = pressing ? pressedBackground : (hovering ? hoverBackground : normalBackground)
        let border = hovering && !pressing ? hoverBorder : normalBorder
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.backgroundColor = background.cgColor
        layer?.borderColor = border.cgColor
        CATransaction.commit()
    }
}

final class ClickThroughView: NSView {
    var onClick: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }
}

enum PanelFactory {
    static func makeNonActivatingPanel(level: NSWindow.Level, size: CGSize) -> NonKeyPanel {
        let panel = NonKeyPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = level
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.ignoresMouseEvents = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        return panel
    }
}
