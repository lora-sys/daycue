import AppKit
import DayCueDomain

@MainActor
class HUDCardView: NSView {
    let cardLayer = CALayer()
    private var backdrop: GlassBackdropView?
    var onClick: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        cardLayer.cornerRadius = 18
        cardLayer.backgroundColor = NSColor(srgbHex: 0xFFFCF8, alpha: 0.30).cgColor
        layer?.addSublayer(cardLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func installGlassBackdrop(material: NSVisualEffectView.Material = .popover) {
        backdrop?.removeFromSuperview()
        let view = GlassBackdropView(
            cornerRadius: cardLayer.cornerRadius,
            material: material,
            shadowOpacity: 0.20,
            shadowRadius: 18,
            shadowOffset: CGSize(width: 0, height: -5)
        )
        addSubview(view, positioned: .below, relativeTo: nil)
        backdrop = view
    }

    override func layout() {
        super.layout()
        cardLayer.frame = bounds
        cardLayer.shadowPath = CGPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), cornerWidth: cardLayer.cornerRadius, cornerHeight: cardLayer.cornerRadius, transform: nil)
        backdrop?.frame = bounds
    }

    func makeAvatar(expression: String, cornerRadius: CGFloat = 12) -> CharacterPortraitView {
        let view = CharacterPortraitView(frame: .zero, imageName: expression, softEdges: false, cornerRadius: cornerRadius)
        view.setAccessibilityElement(false)
        addSubview(view)
        return view
    }

    static func configureLabel(_ label: NSTextField, lines: Int = 1) {
        label.isEditable = false
        label.isSelectable = false
        label.isBordered = false
        label.drawsBackground = false
        label.maximumNumberOfLines = lines
    }
}

@MainActor
final class PrewrapCardView: HUDCardView {
    private let prompt: PrewrapPrompt
    private let duration: TimeInterval
    private let reducedMotion: Bool
    private let titleLabel = NSTextField(labelWithString: "")
    private let avatar: CharacterPortraitView
    private let progressTrackLayer = CALayer()
    private let progressLayer = CALayer()

    init(prompt: PrewrapPrompt, duration: TimeInterval, reducedMotion: Bool) {
        self.prompt = prompt
        self.duration = duration
        self.reducedMotion = reducedMotion
        self.avatar = CharacterPortraitView(
            frame: .zero,
            imageName: CharacterLibrary.Expression.think,
            softEdges: false,
            cornerRadius: 12
        )
        super.init(frame: NSRect(x: 0, y: 0, width: 392, height: 56))
        cardLayer.cornerRadius = 28
        installGlassBackdrop()
        avatar.setAccessibilityElement(false)
        addSubview(avatar)

        progressTrackLayer.backgroundColor = NSColor(srgbHex: 0xF3E2D4).cgColor
        progressTrackLayer.cornerRadius = 1.5
        layer?.addSublayer(progressTrackLayer)

        progressLayer.backgroundColor = NSColor(srgbHex: 0xFF8A3D).cgColor
        progressLayer.cornerRadius = 1.5
        progressLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        layer?.addSublayer(progressLayer)

        let text = "「\(prompt.title)」还有 \(prompt.minutesRemaining) 分钟结束"
        titleLabel.attributedStringValue = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .medium),
                .foregroundColor: NSColor(srgbHex: 0x3B2A2A)
            ]
        )
        titleLabel.lineBreakMode = .byTruncatingTail
        HUDCardView.configureLabel(titleLabel)
        addSubview(titleLabel)

        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel(text)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        avatar.frame = CGRect(x: 10, y: 8, width: 40, height: 40)
        let textX: CGFloat = 62
        let textWidth = bounds.width - textX - 18
        titleLabel.frame = CGRect(x: textX, y: bounds.height - 34, width: textWidth, height: 20)
        let trackY: CGFloat = 14
        progressTrackLayer.frame = CGRect(x: textX, y: trackY, width: textWidth, height: 3)
        progressLayer.bounds = CGRect(x: 0, y: 0, width: textWidth, height: 3)
        progressLayer.position = CGPoint(x: textX, y: trackY + 1.5)
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }

    func startProgressAnimation() {
        guard !reducedMotion else { return }
        let animation = CABasicAnimation(keyPath: "transform.scale.x")
        animation.fromValue = 1.0
        animation.toValue = 0.02
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        progressLayer.add(animation, forKey: "drain")
    }
}

@MainActor
final class StatusCardView: HUDCardView {
    let prompt: StatusPrompt
    private let closeButton = HoverButton()
    private let avatar: CharacterPortraitView
    private let headerLabel = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private let timeLabel = NSTextField(labelWithString: "")
    private let errorLabel = NSTextField(labelWithString: "")
    private var buttons: [HoverButton] = []
    var onClose: (() -> Void)?
    var onPick: ((TaskStatus) -> Bool)?

    init(prompt: StatusPrompt) {
        self.prompt = prompt
        self.avatar = CharacterPortraitView(
            frame: .zero,
            imageName: CharacterLibrary.Expression.smile,
            softEdges: false,
            cornerRadius: 13
        )
        super.init(frame: NSRect(x: 0, y: 0, width: 348, height: 176))
        cardLayer.cornerRadius = 18
        installGlassBackdrop()
        avatar.setAccessibilityElement(false)
        addSubview(avatar)

        headerLabel.stringValue = prompt.isPreviousTask ? "上一项任务" : "任务结束"
        headerLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        headerLabel.textColor = NSColor(srgbHex: 0x8A7166)
        HUDCardView.configureLabel(headerLabel)
        addSubview(headerLabel)

        closeButton.isBordered = false
        closeButton.bezelStyle = .regularSquare
        closeButton.imagePosition = .imageOnly
        if let image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "关闭") {
            closeButton.image = image
            closeButton.contentTintColor = NSColor(srgbHex: 0x8A7166)
        } else {
            closeButton.title = "×"
        }
        closeButton.wantsLayer = true
        closeButton.layer?.cornerRadius = 12
        closeButton.normalBackground = .clear
        closeButton.hoverBackground = NSColor(srgbHex: 0x8A7166, alpha: 0.14)
        closeButton.pressedBackground = NSColor(srgbHex: 0x8A7166, alpha: 0.22)
        closeButton.target = self
        closeButton.action = #selector(closeTapped)
        closeButton.toolTip = "关闭"
        closeButton.setAccessibilityLabel("关闭状态提示")
        addSubview(closeButton)

        titleLabel.attributedStringValue = NSAttributedString(
            string: prompt.title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 16, weight: .semibold),
                .foregroundColor: NSColor(srgbHex: 0x3B2A2A)
            ]
        )
        titleLabel.lineBreakMode = .byTruncatingTail
        HUDCardView.configureLabel(titleLabel)
        addSubview(titleLabel)

        timeLabel.attributedStringValue = NSAttributedString(
            string: prompt.timeRangeText,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular),
                .foregroundColor: NSColor(srgbHex: 0x8A7166)
            ]
        )
        HUDCardView.configureLabel(timeLabel)
        addSubview(timeLabel)

        errorLabel.stringValue = ""
        errorLabel.font = NSFont.systemFont(ofSize: 11, weight: .regular)
        errorLabel.textColor = NSColor(srgbHex: 0xB4533A)
        HUDCardView.configureLabel(errorLabel)
        addSubview(errorLabel)

        let specs: [(TaskStatus, UInt32, UInt32)] = [
            (.completed, 0x3F8A5A, 0xE7F4EB),
            (.incomplete, 0xB4533A, 0xFBE9E2),
            (.skipped, 0x7C6A60, 0xF2EAE3)
        ]
        for (status, textHex, backgroundHex) in specs {
            let button = HoverButton()
            button.isBordered = false
            button.wantsLayer = true
            button.hoverCornerRadius = 10
            button.layer?.cornerRadius = 10
            let base = NSColor(srgbHex: backgroundHex)
            let ink = NSColor(srgbHex: textHex)
            button.normalBackground = base
            button.hoverBackground = base.blended(withFraction: 0.16, of: .white) ?? base
            button.pressedBackground = base.blended(withFraction: 0.10, of: ink) ?? base
            button.normalBorder = ink.withAlphaComponent(0.22)
            button.hoverBorder = ink.withAlphaComponent(0.40)
            button.layer?.borderWidth = 1
            button.layer?.borderColor = button.normalBorder.cgColor
            button.layer?.backgroundColor = base.cgColor
            button.attributedTitle = NSAttributedString(
                string: status.displayName,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14, weight: .medium),
                    .foregroundColor: ink
                ]
            )
            button.tag = status.displayName.hashValue
            button.target = self
            button.action = #selector(statusTapped(_:))
            button.setAccessibilityLabel("标记\(prompt.title)为\(status.displayName)")
            buttons.append(button)
            addSubview(button)
        }

        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("状态确认：\(prompt.title)，\(prompt.timeRangeText)")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var orderedStatuses: [TaskStatus] { [.completed, .incomplete, .skipped] }

    override func layout() {
        super.layout()
        let width = bounds.width
        let height = bounds.height
        avatar.frame = CGRect(x: 14, y: height - 58, width: 44, height: 44)
        headerLabel.frame = CGRect(x: 70, y: height - 28, width: width - 110, height: 16)
        closeButton.frame = CGRect(x: width - 36, y: height - 36, width: 24, height: 24)
        titleLabel.frame = CGRect(x: 70, y: height - 52, width: width - 86, height: 22)
        timeLabel.frame = CGRect(x: 70, y: height - 73, width: width - 86, height: 18)
        let buttonWidth = (width - 28 - 16) / 3
        for (index, button) in buttons.enumerated() {
            button.frame = CGRect(x: 14 + CGFloat(index) * (buttonWidth + 8), y: 34, width: buttonWidth, height: 34)
        }
        errorLabel.frame = CGRect(x: 14, y: 12, width: width - 28, height: 15)
    }

    @objc private func statusTapped(_ sender: NSButton) {
        guard let index = buttons.firstIndex(where: { $0 === sender }), orderedStatuses.indices.contains(index) else {
            return
        }
        pick(orderedStatuses[index])
    }

    private func pick(_ status: TaskStatus) {
        guard let onPick else { return }
        errorLabel.stringValue = ""
        let success = onPick(status)
        if !success {
            errorLabel.stringValue = "保存失败，请重试。"
        }
    }

    @objc private func closeTapped() {
        onClose?()
    }

    func showError(_ message: String) {
        errorLabel.stringValue = message
    }
}

@MainActor
final class ResumeCardView: HUDCardView {
    let prompt: ResumePrompt
    private let avatar: CharacterPortraitView
    private let headerLabel = NSTextField(labelWithString: "继续当前任务")
    private let titleLabel = NSTextField(labelWithString: "")
    private let timeLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(wrappingLabelWithString: "离开期间错过的提醒没有补发。当前任务仍在进行中。")
    private let closeButton = HoverButton()
    var onClose: (() -> Void)?

    init(prompt: ResumePrompt) {
        self.prompt = prompt
        self.avatar = CharacterPortraitView(
            frame: .zero,
            imageName: CharacterLibrary.Expression.focus,
            softEdges: false,
            cornerRadius: 13
        )
        super.init(frame: NSRect(x: 0, y: 0, width: 348, height: 148))
        cardLayer.cornerRadius = 18
        installGlassBackdrop()
        avatar.setAccessibilityElement(false)
        addSubview(avatar)

        headerLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        headerLabel.textColor = NSColor(srgbHex: 0x8A7166)
        HUDCardView.configureLabel(headerLabel)
        addSubview(headerLabel)

        titleLabel.attributedStringValue = NSAttributedString(
            string: prompt.title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 16, weight: .semibold),
                .foregroundColor: NSColor(srgbHex: 0x3B2A2A)
            ]
        )
        titleLabel.lineBreakMode = .byTruncatingTail
        HUDCardView.configureLabel(titleLabel)
        addSubview(titleLabel)

        timeLabel.attributedStringValue = NSAttributedString(
            string: prompt.timeRangeText,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular),
                .foregroundColor: NSColor(srgbHex: 0x8A7166)
            ]
        )
        HUDCardView.configureLabel(timeLabel)
        addSubview(timeLabel)

        detailLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        detailLabel.textColor = NSColor(srgbHex: 0x8A7166)
        detailLabel.maximumNumberOfLines = 2
        detailLabel.lineBreakMode = .byWordWrapping
        HUDCardView.configureLabel(detailLabel, lines: 2)
        addSubview(detailLabel)

        closeButton.isBordered = false
        if let image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "关闭") {
            closeButton.image = image
            closeButton.contentTintColor = NSColor(srgbHex: 0x8A7166)
        } else {
            closeButton.title = "×"
        }
        closeButton.wantsLayer = true
        closeButton.layer?.cornerRadius = 12
        closeButton.normalBackground = .clear
        closeButton.hoverBackground = NSColor(srgbHex: 0x8A7166, alpha: 0.14)
        closeButton.pressedBackground = NSColor(srgbHex: 0x8A7166, alpha: 0.22)
        closeButton.target = self
        closeButton.action = #selector(closeTapped)
        closeButton.setAccessibilityLabel("关闭恢复提示")
        addSubview(closeButton)

        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("继续当前任务：\(prompt.title)，\(prompt.timeRangeText)。离开期间错过的提醒没有补发。")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let width = bounds.width
        let height = bounds.height
        avatar.frame = CGRect(x: 14, y: height - 58, width: 44, height: 44)
        headerLabel.frame = CGRect(x: 70, y: height - 28, width: width - 110, height: 16)
        closeButton.frame = CGRect(x: width - 36, y: height - 36, width: 24, height: 24)
        titleLabel.frame = CGRect(x: 70, y: height - 52, width: width - 86, height: 22)
        timeLabel.frame = CGRect(x: 70, y: height - 73, width: width - 86, height: 18)
        detailLabel.frame = CGRect(x: 14, y: 12, width: width - 28, height: 32)
    }

    override func mouseDown(with event: NSEvent) {
        onClose?()
    }

    @objc private func closeTapped() {
        onClose?()
    }
}

@MainActor
final class ConfirmationToastView: HUDCardView {
    private let label = NSTextField(labelWithString: "")
    private let avatar: CharacterPortraitView

    init(status: TaskStatus) {
        self.avatar = CharacterPortraitView(
            frame: .zero,
            imageName: CharacterLibrary.Expression.ok,
            softEdges: false,
            cornerRadius: 11
        )
        super.init(frame: NSRect(x: 0, y: 0, width: 232, height: 52))
        cardLayer.cornerRadius = 26
        installGlassBackdrop()
        avatar.setAccessibilityElement(false)
        addSubview(avatar)

        let text = "已记录：\(status.displayName)"
        label.attributedStringValue = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .medium),
                .foregroundColor: NSColor(srgbHex: 0x3B2A2A)
            ]
        )
        HUDCardView.configureLabel(label)
        addSubview(label)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel(text)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        avatar.frame = CGRect(x: 8, y: 8, width: 36, height: 36)
        label.frame = CGRect(x: 52, y: (bounds.height - 20) / 2, width: bounds.width - 64, height: 20)
    }
}
