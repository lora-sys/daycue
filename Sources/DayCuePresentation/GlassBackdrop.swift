import AppKit
import QuartzCore

@MainActor
public final class GlassBackdropView: NSView {
    public var cornerRadius: CGFloat {
        didSet { needsLayout = true }
    }

    private let shadowLayer = CALayer()
    private let effectView = NSVisualEffectView()
    private let tintLayer = CAGradientLayer()
    private let sheenLayer = CAGradientLayer()
    private let borderLayer = CAGradientLayer()
    private let borderMask = CAShapeLayer()

    public init(
        cornerRadius: CGFloat,
        material: NSVisualEffectView.Material = .popover,
        tintTop: NSColor = NSColor(srgbRed: 1.0, green: 0.996, blue: 0.976, alpha: 0.72),
        tintBottom: NSColor = NSColor(srgbRed: 0.988, green: 0.949, blue: 0.902, alpha: 0.62),
        tintSecondary: NSColor = NSColor(srgbRed: 1.0, green: 0.898, blue: 0.804, alpha: 0.20),
        shadowOpacity: Float = 0.20,
        shadowRadius: CGFloat = 16,
        shadowOffset: CGSize = CGSize(width: 0, height: -5)
    ) {
        self.cornerRadius = cornerRadius
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = false

        shadowLayer.shadowColor = NSColor(srgbRed: 0.231, green: 0.165, blue: 0.165, alpha: 1).cgColor
        shadowLayer.shadowOpacity = shadowOpacity
        shadowLayer.shadowRadius = shadowRadius
        shadowLayer.shadowOffset = shadowOffset
        shadowLayer.backgroundColor = NSColor(srgbRed: 1.0, green: 0.984, blue: 0.969, alpha: 0.35).cgColor
        layer?.addSublayer(shadowLayer)

        effectView.material = material
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.wantsLayer = true
        effectView.layer?.masksToBounds = true
        addSubview(effectView)

        tintLayer.colors = [tintTop.cgColor, tintBottom.cgColor, tintSecondary.cgColor]
        tintLayer.locations = [0, 0.62, 1]
        tintLayer.startPoint = CGPoint(x: 0.1, y: 1)
        tintLayer.endPoint = CGPoint(x: 0.9, y: 0)
        effectView.layer?.addSublayer(tintLayer)

        sheenLayer.colors = [
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.42).cgColor,
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.0).cgColor
        ]
        sheenLayer.startPoint = CGPoint(x: 0.5, y: 1)
        sheenLayer.endPoint = CGPoint(x: 0.5, y: 0.52)
        effectView.layer?.addSublayer(sheenLayer)

        borderLayer.colors = [
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.96).cgColor,
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.30).cgColor,
            NSColor(srgbRed: 0.925, green: 0.831, blue: 0.749, alpha: 0.72).cgColor
        ]
        borderLayer.startPoint = CGPoint(x: 0.1, y: 1)
        borderLayer.endPoint = CGPoint(x: 0.9, y: 0)
        borderMask.fillColor = NSColor.clear.cgColor
        borderMask.strokeColor = NSColor.black.cgColor
        borderMask.lineWidth = 1
        borderLayer.mask = borderMask
        effectView.layer?.addSublayer(borderLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    public override func layout() {
        super.layout()
        let bounds = self.bounds
        guard bounds.width > 0, bounds.height > 0 else { return }
        shadowLayer.frame = bounds
        shadowLayer.cornerRadius = cornerRadius
        shadowLayer.shadowPath = CGPath(
            roundedRect: bounds.insetBy(dx: 1, dy: 1),
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )
        effectView.frame = bounds
        effectView.layer?.cornerRadius = cornerRadius
        tintLayer.frame = effectView.bounds
        sheenLayer.frame = effectView.bounds
        borderLayer.frame = effectView.bounds
        borderMask.frame = borderLayer.bounds
        borderMask.path = CGPath(
            roundedRect: borderLayer.bounds.insetBy(dx: 0.75, dy: 0.75),
            cornerWidth: max(0, cornerRadius - 0.75),
            cornerHeight: max(0, cornerRadius - 0.75),
            transform: nil
        )
    }
}
