import AppKit
import CoreGraphics

/// Loads the character artwork extracted from design/04-character-kurisu.png.
/// Assets are copied into DayCue.app/Contents/Resources/Characters by scripts/build-app.sh.
@MainActor
public enum CharacterLibrary {
    public enum Portrait {
        public static let hero = "character-hero"
        public static let defaultPose = "character-default"
        public static let thinkPose = "character-think"
        public static let readPose = "character-read"
        public static let remindPose = "character-remind"
    }

    public enum Expression {
        public static let smile = "expression-smile"
        public static let focus = "expression-focus"
        public static let ok = "expression-ok"
        public static let happy = "expression-happy"
        public static let think = "expression-think"
        public static let shy = "expression-shy"
    }

    private static var imageCache: [String: NSImage] = [:]
    private static var portraitCache: [String: NSImage] = [:]
    static var overrideResourceDirectory: URL?

    public static func image(named name: String) -> NSImage? {
        if let cached = imageCache[name] {
            return cached
        }
        guard let url = resourceURL(for: name) else {
            return nil
        }
        guard let image = NSImage(contentsOf: url) else {
            return nil
        }
        imageCache[name] = image
        return image
    }

    public static func portrait(named name: String) -> NSImage? {
        if let cached = portraitCache[name] {
            return cached
        }
        guard let source = image(named: name), let masked = makeSoftPortrait(from: source) else {
            return nil
        }
        portraitCache[name] = masked
        return masked
    }

    private static func resourceURL(for name: String) -> URL? {
        if let override = overrideResourceDirectory {
            let candidate = override.appendingPathComponent("\(name).png")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        let candidates: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent("Characters/\(name).png"),
            Bundle.main.resourceURL?.appendingPathComponent("Assets/Characters/\(name).png")
        ]
        for candidate in candidates.compactMap({ $0 }) where FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }
        return nil
    }

    /// Fades the left and bottom edges of a portrait so it blends into the dark fullscreen scene.
    private static func makeSoftPortrait(from source: NSImage) -> NSImage? {
        guard let cg = source.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        let width = cg.width
        let height = cg.height
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        context.draw(cg, in: rect)
        context.setBlendMode(.destinationIn)
        guard let clear = CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0]),
              let opaque = CGColor(colorSpace: colorSpace, components: [0, 0, 0, 1]) else {
            return nil
        }
        let colors = [clear, opaque, opaque] as CFArray
        if let horizontal = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 0.32, 1]) {
            context.drawLinearGradient(
                horizontal,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: CGFloat(width), y: 0),
                options: []
            )
        }
        if let vertical = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 0.20, 1]) {
            context.drawLinearGradient(
                vertical,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: 0, y: CGFloat(height)),
                options: []
            )
        }
        context.setBlendMode(.normal)
        guard let masked = context.makeImage() else {
            return nil
        }
        return NSImage(cgImage: masked, size: NSSize(width: width, height: height))
    }
}

/// Image-backed character view used by the fullscreen reminder and HUD cards.
@MainActor
final class CharacterPortraitView: NSView {
    private let imageView = NSImageView()
    private var currentImageName: String?

    init(frame frameRect: NSRect, imageName: String? = nil, softEdges: Bool = false, cornerRadius: CGFloat = 0) {
        self.softEdges = softEdges
        super.init(frame: frameRect)
        wantsLayer = true
        if cornerRadius > 0 {
            layer?.cornerRadius = cornerRadius
            layer?.masksToBounds = true
        } else if softEdges {
            layer?.masksToBounds = false
        } else {
            layer?.cornerRadius = 10
            layer?.masksToBounds = true
        }
        layer?.backgroundColor = NSColor(srgbHex: 0xFFEBD9).cgColor
        imageView.frame = bounds
        imageView.autoresizingMask = [.width, .height]
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.isEditable = false
        imageView.setAccessibilityElement(false)
        addSubview(imageView)
        if let imageName {
            setImage(named: imageName)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private let softEdges: Bool

    func setImage(named name: String) {
        guard name != currentImageName || imageView.image == nil else { return }
        currentImageName = name
        let loaded = softEdges ? CharacterLibrary.portrait(named: name) : CharacterLibrary.image(named: name)
        imageView.image = loaded ?? CharacterLibraryFallback.tile(size: bounds.size)
        imageView.imageScaling = .scaleProportionallyUpOrDown
    }
}

@MainActor
enum CharacterLibraryFallback {
    static func tile(size: NSSize) -> NSImage {
        let canvas = NSSize(width: max(size.width, 8), height: max(size.height, 8))
        return NSImage(size: canvas, flipped: false) { rect in
            NSColor(srgbHex: 0xFFEBD9).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10).fill()
            NSColor(srgbHex: 0xFF8A3D).setStroke()
            let ring = NSBezierPath(ovalIn: rect.insetBy(dx: rect.width * 0.26, dy: rect.height * 0.22))
            ring.lineWidth = max(2, rect.width * 0.05)
            ring.stroke()
            return true
        }
    }
}
