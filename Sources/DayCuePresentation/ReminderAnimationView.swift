import AppKit
import DayCueDomain
import QuartzCore

@MainActor
final class ReminderAnimationView: NSView {
    let prompt: StartPrompt
    let reducedMotion: Bool
    var onClick: (() -> Void)?

    private let gradientLayer = CAGradientLayer()
    private let glowLayer = CAGradientLayer()
    private let effectsLayer = CALayer()
    private let emitterLayer = CAEmitterLayer()
    private let scanLayer = CAGradientLayer()
    private var ringLayers: [(layer: CAShapeLayer, finalOpacity: Float)] = []
    private let doneRingLayer = CAShapeLayer()
    private let doneCheckLayer = CAShapeLayer()

    private let tagLabel = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private let timeLabel = NSTextField(labelWithString: "")
    private let questionLabel = NSTextField(labelWithString: "")
    private let doneLabel = NSTextField(labelWithString: "")
    private let hintLabel = NSTextField(labelWithString: "")
    private let brandLabel = NSTextField(labelWithString: "DayCue")

    private let characterView: CharacterPortraitView
    private var finalCharacterFrame: NSRect = .zero
    private var ringCenter: CGPoint = .zero
    private var ringRadius: CGFloat = 36
    private var didAnimate = false
    private var currentLayout: ReminderLayout?
    private var appliedTypography: ReminderTypography?

    private let cream = NSColor(srgbHex: 0xFFF7EF)
    private let warmOrange = NSColor(srgbHex: 0xFF8A3D)
    private let peach = NSColor(srgbHex: 0xF3D7C4)

    init(frame frameRect: NSRect, prompt: StartPrompt, reducedMotion: Bool) {
        self.prompt = prompt
        self.reducedMotion = reducedMotion
        self.characterView = CharacterPortraitView(
            frame: NSRect(x: 0, y: 0, width: 10, height: 10),
            imageName: CharacterLibrary.Portrait.hero,
            softEdges: true
        )
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbHex: 0x1C1215).cgColor
        layer?.masksToBounds = true
        setupBackground()
        setupLabels()
        setupCharacter()
        if !reducedMotion {
            setupEffects()
        } else {
            doneLabel.isHidden = true
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("开始提醒：\(prompt.title)，\(prompt.timeRangeText)")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }

    private var durationText: String {
        let minutes = max(1, prompt.endMinute - prompt.startMinute)
        if minutes >= 60 {
            let hours = minutes / 60
            let rest = minutes % 60
            return rest == 0 ? "\(hours) 小时" : "\(hours) 小时 \(rest) 分钟"
        }
        return "\(minutes) 分钟"
    }

    private var timeText: String {
        "\(prompt.timeRangeText)  ·  预计 \(durationText)"
    }

    private func setupBackground() {
        gradientLayer.type = .radial
        gradientLayer.colors = [
            NSColor(srgbHex: 0x6B3523).cgColor,
            NSColor(srgbHex: 0x371E1B).cgColor,
            NSColor(srgbHex: 0x1B1215).cgColor
        ]
        gradientLayer.locations = [0, 0.52, 1]
        gradientLayer.startPoint = CGPoint(x: 0.70, y: 0.56)
        gradientLayer.endPoint = CGPoint(x: 1.34, y: 1.22)
        layer?.addSublayer(gradientLayer)

        glowLayer.type = .radial
        glowLayer.colors = [
            NSColor(srgbHex: 0xFF8A3D, alpha: 0.32).cgColor,
            NSColor(srgbHex: 0xFF7A2A, alpha: 0.12).cgColor,
            NSColor(srgbHex: 0xFF8A3D, alpha: 0).cgColor
        ]
        glowLayer.locations = [0, 0.52, 1]
        glowLayer.startPoint = CGPoint(x: 0.76, y: 0.54)
        glowLayer.endPoint = CGPoint(x: 1.10, y: 0.98)
        layer?.addSublayer(glowLayer)

        brandLabel.wantsLayer = true
        addSubview(brandLabel)
    }

    private func setupLabels() {
        titleLabel.maximumNumberOfLines = 2
        titleLabel.lineBreakMode = .byWordWrapping
        titleLabel.alignment = .left
        titleLabel.cell?.wraps = true
        timeLabel.alignment = .left
        questionLabel.alignment = .left
        doneLabel.alignment = .center
        hintLabel.alignment = .left

        for label in [tagLabel, titleLabel, timeLabel, questionLabel, doneLabel, hintLabel] {
            label.isEditable = false
            label.isSelectable = false
            label.isBordered = false
            label.drawsBackground = false
            label.wantsLayer = true
            addSubview(label)
        }
        doneLabel.layer?.opacity = 0
    }

    private func applyTypographyIfNeeded(_ model: ReminderLayout) {
        guard appliedTypography != model.typography else { return }
        appliedTypography = model.typography
        let t = model.typography
        let alignLeft = NSMutableParagraphStyle()
        alignLeft.alignment = .left
        alignLeft.lineBreakMode = .byCharWrapping

        brandLabel.attributedStringValue = NSAttributedString(
            string: ReminderLayout.brandText,
            attributes: [
                .font: ReminderLayout.brandFont(t),
                .foregroundColor: NSColor(srgbHex: 0xFFF7EF, alpha: 0.72),
                .kern: 0.6
            ]
        )
        tagLabel.attributedStringValue = NSAttributedString(
            string: ReminderLayout.tagText,
            attributes: [
                .font: ReminderLayout.tagFont(t),
                .foregroundColor: NSColor(srgbHex: 0xFFA45C),
                .kern: 2.0
            ]
        )
        titleLabel.attributedStringValue = NSAttributedString(
            string: prompt.title,
            attributes: [
                .font: ReminderLayout.titleFont(model.titleFontSize),
                .foregroundColor: cream,
                .paragraphStyle: alignLeft
            ]
        )
        titleLabel.maximumNumberOfLines = max(1, model.titleLines)
        titleLabel.cell?.truncatesLastVisibleLine = true
        timeLabel.attributedStringValue = NSAttributedString(
            string: timeText,
            attributes: [
                .font: ReminderLayout.timeFont(t),
                .foregroundColor: peach
            ]
        )
        questionLabel.attributedStringValue = NSAttributedString(
            string: ReminderLayout.questionText,
            attributes: [
                .font: ReminderLayout.questionFont(t),
                .foregroundColor: NSColor(srgbHex: 0xFFF7EF, alpha: 0.94)
            ]
        )
        doneLabel.attributedStringValue = NSAttributedString(
            string: ReminderLayout.doneText,
            attributes: [
                .font: ReminderLayout.doneFont(t),
                .foregroundColor: cream
            ]
        )
        hintLabel.attributedStringValue = NSAttributedString(
            string: ReminderLayout.hintText,
            attributes: [
                .font: ReminderLayout.hintFont(t),
                .foregroundColor: NSColor(srgbHex: 0xFFF7EF, alpha: 0.60)
            ]
        )
    }

    private func setupCharacter() {
        addSubview(characterView)
        characterView.setAccessibilityElement(false)
    }

    private func setupEffects() {
        effectsLayer.frame = bounds
        effectsLayer.masksToBounds = true
        layer?.addSublayer(effectsLayer)

        scanLayer.colors = [
            NSColor.clear.cgColor,
            NSColor(srgbHex: 0xFF8A3D, alpha: 0.42).cgColor,
            NSColor.clear.cgColor
        ]
        scanLayer.locations = [0, 0.5, 1]
        scanLayer.opacity = 0
        effectsLayer.addSublayer(scanLayer)

        emitterLayer.emitterShape = .circle
        emitterLayer.emitterMode = .outline
        emitterLayer.birthRate = 1
        emitterLayer.opacity = 0
        emitterLayer.emitterCells = [
            makeEmitterCell(color: NSColor(srgbHex: 0xFF8A3D), birthRate: 14),
            makeEmitterCell(color: NSColor(srgbHex: 0xFFE1C4), birthRate: 12)
        ]
        effectsLayer.addSublayer(emitterLayer)

        doneRingLayer.fillColor = nil
        doneRingLayer.strokeColor = NSColor(srgbHex: 0xFF9B4F).cgColor
        doneRingLayer.lineWidth = 3
        doneRingLayer.lineCap = .round
        doneRingLayer.opacity = 0
        effectsLayer.addSublayer(doneRingLayer)

        doneCheckLayer.fillColor = nil
        doneCheckLayer.strokeColor = cream.cgColor
        doneCheckLayer.lineWidth = 4
        doneCheckLayer.lineCap = .round
        doneCheckLayer.lineJoin = .round
        doneCheckLayer.opacity = 0
        effectsLayer.addSublayer(doneCheckLayer)
    }

    private func makeEmitterCell(color: NSColor, birthRate: Float) -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = particleImage(color: color.cgColor)
        cell.birthRate = birthRate
        cell.lifetime = 1.9
        cell.velocity = 58
        cell.velocityRange = 34
        cell.emissionRange = .pi * 2
        cell.yAcceleration = 10
        cell.scale = 0.38
        cell.scaleRange = 0.22
        cell.scaleSpeed = -0.08
        cell.alphaSpeed = -0.55
        cell.spin = 0.4
        cell.spinRange = 0.8
        return cell
    }

    private func particleImage(color: CGColor) -> CGImage? {
        let size = 24
        guard let context = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        let colors = [color, color.copy(alpha: 0) ?? color] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else {
            return nil
        }
        let center = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: CGFloat(size) / 2, options: [])
        return context.makeImage()
    }

    override func layout() {
        super.layout()
        let bounds = self.bounds
        guard bounds.width > 1, bounds.height > 1 else { return }
        gradientLayer.frame = bounds
        glowLayer.frame = bounds
        effectsLayer.frame = bounds
        let model = ReminderLayout.make(
            bounds: bounds.size,
            title: prompt.title,
            timeText: timeText,
            reducedMotion: reducedMotion
        )
        currentLayout = model
        applyTypographyIfNeeded(model)
        applyFrames(model)
    }

    private func applyFrames(_ model: ReminderLayout) {
        finalCharacterFrame = model.characterFrame
        ringCenter = model.ringCenter
        ringRadius = model.ringRadius
        brandLabel.frame = model.brandFrame
        tagLabel.frame = model.tagFrame
        titleLabel.frame = model.titleFrame
        timeLabel.frame = model.timeFrame
        questionLabel.frame = model.questionFrame
        hintLabel.frame = model.hintFrame
        characterView.frame = finalCharacterFrame
        gradientLayer.startPoint = model.gradientStartPoint
        gradientLayer.endPoint = CGPoint(
            x: model.gradientStartPoint.x + 0.64,
            y: model.gradientStartPoint.y + 0.66
        )
        glowLayer.startPoint = model.glowStartPoint
        glowLayer.endPoint = CGPoint(
            x: model.glowStartPoint.x + 0.34,
            y: model.glowStartPoint.y + 0.44
        )
        layoutDoneLayers(model)
    }

    private func layoutDoneLayers(_ model: ReminderLayout) {
        let center = model.ringCenter
        let radius = model.ringRadius
        doneRingLayer.frame = effectsLayer.bounds
        doneRingLayer.lineWidth = max(2, 3 * model.scale)
        doneRingLayer.path = CGPath(
            ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2),
            transform: nil
        )

        let check = CGMutablePath()
        check.move(to: CGPoint(x: center.x - radius * 0.40, y: center.y + radius * 0.02))
        check.addLine(to: CGPoint(x: center.x - radius * 0.10, y: center.y - radius * 0.30))
        check.addLine(to: CGPoint(x: center.x + radius * 0.44, y: center.y + radius * 0.34))
        doneCheckLayer.frame = effectsLayer.bounds
        doneCheckLayer.lineWidth = max(3, 4 * model.scale)
        doneCheckLayer.path = check
        doneLabel.frame = model.doneLabelFrame
    }

    func startAnimationIfNeeded() {
        guard !didAnimate else { return }
        didAnimate = true
        let bounds = self.bounds
        guard bounds.width > 1 else { return }
        let model = ReminderLayout.make(
            bounds: bounds.size,
            title: prompt.title,
            timeText: timeText,
            reducedMotion: reducedMotion
        )
        currentLayout = model
        applyTypographyIfNeeded(model)
        applyFrames(model)

        if reducedMotion {
            for label in [tagLabel, titleLabel, timeLabel, questionLabel, hintLabel, brandLabel] {
                label.alphaValue = 1
                label.layer?.opacity = 1
            }
            brandLabel.alphaValue = 0.75
            doneLabel.isHidden = true
            doneRingLayer.opacity = 0
            doneCheckLayer.opacity = 0
            characterView.alphaValue = 1
            return
        }

        let now = CACurrentMediaTime()

        // Beat 1 (0.0–0.3s): brand and expanding time rings.
        let base = model.particleBase
        let radii: [CGFloat] = [base * 0.42, base * 0.66, base * 0.90, base * 1.16, base * 1.46]
        let center = model.ringCenter
        for (index, radius) in radii.enumerated() {
            let size = radius * 2
            let ring = CAShapeLayer()
            ring.frame = CGRect(x: center.x - radius, y: center.y - radius, width: size, height: size)
            ring.path = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: size, height: size), transform: nil)
            ring.fillColor = nil
            let isAccent = index % 2 == 0
            ring.strokeColor = (isAccent ? NSColor(srgbHex: 0xFFA45C) : cream).cgColor.copy(alpha: isAccent ? 0.30 : 0.15)
            ring.lineWidth = isAccent ? 1.6 : 1.0
            if index == 2 {
                ring.lineDashPattern = [4, 10]
            }
            let finalOpacity: Float = 0.62 - Float(index) * 0.08
            ring.opacity = 0
            effectsLayer.addSublayer(ring)
            ringLayers.append((ring, finalOpacity))

            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0
            fade.toValue = finalOpacity
            fade.duration = 0.36
            fade.beginTime = now + 0.03 + Double(index) * 0.04
            fade.fillMode = .backwards
            ring.add(fade, forKey: "fadeIn")

            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 0.55
            scale.toValue = 1.03
            scale.duration = 2.8
            scale.timingFunction = CAMediaTimingFunction(name: .easeOut)
            scale.beginTime = now
            scale.fillMode = .backwards
            ring.add(scale, forKey: "expand")

            if index == 2 {
                let rotate = CABasicAnimation(keyPath: "transform.rotation.z")
                rotate.fromValue = 0
                rotate.toValue = CGFloat.pi * 2 * 0.32
                rotate.duration = 3.0
                rotate.beginTime = now
                rotate.fillMode = .backwards
                ring.add(rotate, forKey: "rotate")
            }
            ring.opacity = finalOpacity
        }

        scanLayer.frame = CGRect(x: bounds.midX - bounds.width * 0.3, y: bounds.height + 10, width: bounds.width * 0.6, height: 2)
        let scanMove = CABasicAnimation(keyPath: "position.y")
        scanMove.fromValue = bounds.height + 12
        scanMove.toValue = -12
        scanMove.duration = 2.2
        scanMove.beginTime = now + 0.2
        scanMove.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scanMove.fillMode = .backwards
        scanLayer.add(scanMove, forKey: "scan")

        let scanOpacity = CAKeyframeAnimation(keyPath: "opacity")
        scanOpacity.values = [0, 0.8, 0.45, 0]
        scanOpacity.keyTimes = [0, 0.15, 0.8, 1]
        scanOpacity.duration = 2.3
        scanOpacity.beginTime = now + 0.2
        scanOpacity.fillMode = .backwards
        scanLayer.add(scanOpacity, forKey: "scanOpacity")
        scanLayer.opacity = 0

        emitterLayer.frame = bounds
        emitterLayer.emitterPosition = model.ringCenter
        emitterLayer.emitterSize = CGSize(width: base * 0.9, height: base * 0.9)
        emitterLayer.beginTime = now
        emitterLayer.opacity = 0.8
        let emitterFade = CABasicAnimation(keyPath: "opacity")
        emitterFade.fromValue = 0
        emitterFade.toValue = 0.8
        emitterFade.duration = 0.4
        emitterFade.beginTime = now + 0.15
        emitterFade.fillMode = .backwards
        emitterLayer.add(emitterFade, forKey: "fadeIn")

        // Labels: reset to fully visible model opacity, then stage them in.
        for label in [tagLabel, titleLabel, timeLabel, questionLabel, hintLabel, brandLabel] {
            label.alphaValue = 1
            label.layer?.opacity = 1
        }
        animateLabelIn(brandLabel, now: now, delay: 0.02, finalOpacity: 0.72)
        animateLabelIn(tagLabel, now: now, delay: 0.78, finalOpacity: 1)
        animateLabelIn(titleLabel, now: now, delay: 0.88, finalOpacity: 1)
        animateLabelIn(timeLabel, now: now, delay: 1.02, finalOpacity: 1)
        animateLabelIn(questionLabel, now: now, delay: 1.40, finalOpacity: 1)
        animateLabelIn(hintLabel, now: now, delay: 1.54, finalOpacity: 0.60)

        // Beat 2 (0.3–0.8s): character enters.
        characterView.frame = finalCharacterFrame.offsetBy(
            dx: model.characterEnterOffset.width,
            dy: model.characterEnterOffset.height
        )
        characterView.alphaValue = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.5
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.characterView.animator().frame = self.finalCharacterFrame
                self.characterView.animator().alphaValue = 1
            }
        }

        // Beat 5 (2.4–3.0s): swap to the completion mark while the panel fades out.
        let swapAt = now + 2.30
        for label in [tagLabel, titleLabel, timeLabel, questionLabel, hintLabel, brandLabel] {
            fadeOutLabel(label, at: swapAt)
        }
        let doneFade = CABasicAnimation(keyPath: "opacity")
        doneFade.fromValue = 0
        doneFade.toValue = 1
        doneFade.duration = 0.22
        doneFade.beginTime = swapAt
        doneFade.fillMode = .forwards
        doneFade.isRemovedOnCompletion = false
        doneLabel.layer?.opacity = 0
        doneLabel.layer?.add(doneFade, forKey: "doneFadeIn")

        let ringFade = CABasicAnimation(keyPath: "opacity")
        ringFade.fromValue = 0
        ringFade.toValue = 1
        ringFade.duration = 0.16
        ringFade.beginTime = swapAt
        ringFade.fillMode = .forwards
        ringFade.isRemovedOnCompletion = false
        doneRingLayer.opacity = 0
        doneRingLayer.add(ringFade, forKey: "ringFadeIn")
        let ringDraw = CABasicAnimation(keyPath: "strokeEnd")
        ringDraw.fromValue = 0
        ringDraw.toValue = 1
        ringDraw.duration = 0.32
        ringDraw.beginTime = swapAt
        ringDraw.timingFunction = CAMediaTimingFunction(name: .easeOut)
        ringDraw.fillMode = .forwards
        ringDraw.isRemovedOnCompletion = false
        doneRingLayer.add(ringDraw, forKey: "ringDraw")

        let checkFade = CABasicAnimation(keyPath: "opacity")
        checkFade.fromValue = 0
        checkFade.toValue = 1
        checkFade.duration = 0.14
        checkFade.beginTime = swapAt + 0.14
        checkFade.fillMode = .forwards
        checkFade.isRemovedOnCompletion = false
        doneCheckLayer.opacity = 0
        doneCheckLayer.add(checkFade, forKey: "checkFadeIn")
        let checkDraw = CABasicAnimation(keyPath: "strokeEnd")
        checkDraw.fromValue = 0
        checkDraw.toValue = 1
        checkDraw.duration = 0.2
        checkDraw.beginTime = swapAt + 0.14
        checkDraw.timingFunction = CAMediaTimingFunction(name: .easeOut)
        checkDraw.fillMode = .forwards
        checkDraw.isRemovedOnCompletion = false
        doneCheckLayer.add(checkDraw, forKey: "checkDraw")
    }

    private func animateLabelIn(_ label: NSTextField, now: CFTimeInterval, delay: TimeInterval, finalOpacity: Float) {
        guard let layer = label.layer else { return }
        layer.opacity = finalOpacity
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = finalOpacity
        fade.duration = 0.55
        fade.beginTime = now + delay
        fade.fillMode = .backwards
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(fade, forKey: "labelFade")

        let rise = CABasicAnimation(keyPath: "transform.translation.y")
        rise.fromValue = -12
        rise.toValue = 0
        rise.duration = 0.55
        rise.beginTime = now + delay
        rise.fillMode = .backwards
        rise.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(rise, forKey: "labelRise")
    }

    private func fadeOutLabel(_ label: NSTextField, at time: CFTimeInterval) {
        guard let layer = label.layer else { return }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = layer.opacity
        fade.toValue = 0
        fade.duration = 0.18
        fade.beginTime = time
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        layer.add(fade, forKey: "labelFadeOut")
    }
}

extension NSColor {
    convenience init(srgbHex hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}
