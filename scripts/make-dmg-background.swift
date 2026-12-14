#!/usr/bin/swift
import AppKit
import CoreGraphics
import Foundation

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/dmg-background.png"
let root = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.deletingLastPathComponent().deletingLastPathComponent()
let assetsDir = root.appendingPathComponent("Resources/Assets")
let width = 1536
let height = 960

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255
    let g = CGFloat((hex >> 8) & 0xFF) / 255
    let b = CGFloat(hex & 0xFF) / 255
    return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

func topY(_ top: CGFloat) -> CGFloat { CGFloat(height) - top }

func drawText(
    _ text: String,
    leftX: CGFloat? = nil,
    centerX: CGFloat? = nil,
    top: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0
) -> CGSize {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .left
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .paragraphStyle: paragraph,
        .kern: kern
    ]
    let string = NSAttributedString(string: text, attributes: attributes)
    let size = string.size()
    let x: CGFloat
    if let leftX {
        x = leftX
    } else if let centerX {
        x = centerX - size.width / 2
    } else {
        x = 0
    }
    let rect = NSRect(x: x, y: topY(top) - size.height, width: size.width + 8, height: size.height)
    string.draw(in: rect)
    return size
}

func drawTextCentered(
    _ text: String,
    centerX: CGFloat,
    centerTop: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0
) -> CGSize {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .paragraphStyle: paragraph,
        .kern: kern
    ]
    let string = NSAttributedString(string: text, attributes: attributes)
    let size = string.size()
    let rect = NSRect(
        x: centerX - size.width / 2,
        y: topY(centerTop) - size.height / 2,
        width: size.width,
        height: size.height
    )
    string.draw(in: rect)
    return size
}

func serifFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let descriptor = base.fontDescriptor.withDesign(.serif), let font = NSFont(descriptor: descriptor, size: size) {
        return font
    }
    return base
}

func tinted(_ image: NSImage, color tint: NSColor) -> NSImage {
    let size = image.size
    return NSImage(size: size, flipped: false) { rect in
        image.draw(in: rect)
        tint.set()
        rect.fill(using: .sourceAtop)
        return true
    }
}

func symbolImage(_ name: String, pointSize: CGFloat) -> NSImage? {
    guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil),
          let configured = base.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)) else {
        return nil
    }
    return tinted(configured, color: color(0xF28A3C))
}

func drawSymbol(_ name: String, in rect: NSRect) {
    guard let image = symbolImage(name, pointSize: rect.height * 0.78) else { return }
    let size = image.size
    let scale = min(rect.width / size.width, rect.height / size.height)
    let drawSize = NSSize(width: size.width * scale, height: size.height * scale)
    let drawRect = NSRect(
        x: rect.midX - drawSize.width / 2,
        y: rect.midY - drawSize.height / 2,
        width: drawSize.width,
        height: drawSize.height
    )
    image.draw(in: drawRect)
}

func loadCGImage(_ url: URL) -> CGImage? {
    guard let image = NSImage(contentsOf: url) else { return nil }
    return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
}

func softMasked(_ source: CGImage, horizontalFade: CGFloat, verticalFade: CGFloat) -> CGImage? {
    let w = source.width
    let h = source.height
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else { return nil }
    context.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))
    context.setBlendMode(.destinationIn)
    guard let clear = CGColor(colorSpace: space, components: [0, 0, 0, 0]),
          let opaque = CGColor(colorSpace: space, components: [0, 0, 0, 1]) else { return nil }
    if horizontalFade > 0 {
        let colors = [clear, opaque, opaque] as CFArray
        let locations: [CGFloat] = [0, horizontalFade, 1]
        if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: locations) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: w, y: 0), options: [])
        }
    }
    if verticalFade > 0 {
        let colors = [clear, opaque, opaque] as CFArray
        let locations: [CGFloat] = [0, verticalFade, 1]
        if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: locations) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: h), options: [])
        }
    }
    context.setBlendMode(.normal)
    return context.makeImage()
}

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else { fatalError("cannot create bitmap") }
rep.size = NSSize(width: width, height: height)
NSGraphicsContext.saveGraphicsState()
guard let graphicsContext = NSGraphicsContext(bitmapImageRep: rep) else { fatalError("no context") }
NSGraphicsContext.current = graphicsContext
graphicsContext.imageInterpolation = .high
let cg = graphicsContext.cgContext

// Background gradient: warm cream, slightly deeper toward the bottom-left.
let canvas = NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height))
NSGradient(starting: color(0xFFFCF7), ending: color(0xFFEDD8))?.draw(in: canvas, angle: -70)

// Ambient warm glow behind the character and left brand block.
func radialGlow(center: CGPoint, radius: CGFloat, hex: UInt32, alpha: CGFloat) {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let gradient = CGGradient(
            colorsSpace: space,
            colors: [color(hex, alpha).cgColor, color(hex, 0).cgColor] as CFArray,
            locations: [0, 1]
          ) else { return }
    cg.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}
radialGlow(center: CGPoint(x: 1300, y: topY(260)), radius: 640, hex: 0xFFC690, alpha: 0.55)
radialGlow(center: CGPoint(x: 220, y: topY(160)), radius: 480, hex: 0xFFE3C2, alpha: 0.65)

// Soft skyline silhouette behind the waves on the left.
func skylineBlock(x: CGFloat, top: CGFloat, w: CGFloat, h: CGFloat) {
    let rect = NSRect(x: x, y: topY(top + h), width: w, height: h)
    color(0xE9A267, 0.14).setFill()
    NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10).fill()
}
skylineBlock(x: 40, top: 664, w: 58, h: 236)
skylineBlock(x: 110, top: 706, w: 46, h: 194)
skylineBlock(x: 168, top: 652, w: 70, h: 248)
skylineBlock(x: 250, top: 718, w: 52, h: 182)
color(0xE9A267, 0.16).setFill()
NSBezierPath(ovalIn: NSRect(x: 62, y: topY(668), width: 92, height: 40)).fill()
let mast = NSBezierPath()
mast.move(to: NSPoint(x: 202, y: topY(652)))
mast.line(to: NSPoint(x: 202, y: topY(598)))
mast.lineWidth = 4
mast.lineCapStyle = .round
color(0xE9A267, 0.18).setStroke()
mast.stroke()

// Character bust blending into the right side.
if let heroURL = Optional(assetsDir.appendingPathComponent("Characters/character-hero.png")),
   let source = loadCGImage(heroURL),
   let masked = softMasked(source, horizontalFade: 0.32, verticalFade: 0.24) {
    let charHeight: CGFloat = 720
    let charWidth = charHeight * CGFloat(source.width) / CGFloat(source.height)
    let charTop: CGFloat = -14
    let charX: CGFloat = 928
    cg.saveGState()
    cg.interpolationQuality = .high
    cg.draw(masked, in: CGRect(x: charX, y: topY(charTop + charHeight), width: charWidth, height: charHeight))
    cg.restoreGState()
}

// Brand block (top-left): real app icon, serif wordmark, tagline.
if let icon = loadCGImage(assetsDir.appendingPathComponent("AppIcon-1024.png")) {
    cg.saveGState()
    cg.interpolationQuality = .high
    cg.draw(icon, in: CGRect(x: 132, y: topY(172), width: 92, height: 92))
    cg.restoreGState()
}
let titleFont = serifFont(size: 86, weight: .bold)
_ = drawText("DayCue", leftX: 246, top: 84, font: titleFont, color: color(0x3B2A2A), kern: 0.5)
_ = drawText("专注当下 · 高效规划 · 状态记录", leftX: 248, top: 190, font: NSFont.systemFont(ofSize: 28, weight: .medium), color: color(0x6B5147), kern: 1.2)

// Frosted central glass panel where Finder draws DayCue.app and Applications.
let panelRect = NSRect(x: 300, y: topY(724), width: 936, height: 432)
let panel = NSBezierPath(roundedRect: panelRect, xRadius: 54, yRadius: 54)
let panelShadow = NSShadow()
panelShadow.shadowBlurRadius = 46
panelShadow.shadowOffset = NSSize(width: 0, height: -16)
panelShadow.shadowColor = color(0xD9955A, 0.20)
NSGraphicsContext.saveGraphicsState()
panelShadow.set()
color(0xFFFBF6, 0.70).setFill()
panel.fill()
NSGraphicsContext.restoreGraphicsState()
color(0xFFFBF6, 0.56).setFill()
panel.fill()
panel.lineWidth = 3
color(0xFFFFFF, 0.9).setStroke()
panel.stroke()

// Curved arrow between the two Finder icons (centers at 498 and 1030, top-based y 444).
let arrowShadow = NSShadow()
arrowShadow.shadowBlurRadius = 18
arrowShadow.shadowOffset = NSSize(width: 0, height: -7)
arrowShadow.shadowColor = color(0xD47A1E, 0.26)
NSGraphicsContext.saveGraphicsState()
arrowShadow.set()
let arrowPath = NSBezierPath()
arrowPath.move(to: NSPoint(x: 662, y: topY(462)))
arrowPath.curve(to: NSPoint(x: 822, y: topY(442)), controlPoint1: NSPoint(x: 734, y: topY(410)), controlPoint2: NSPoint(x: 794, y: topY(414)))
arrowPath.lineWidth = 22
arrowPath.lineCapStyle = .round
color(0xFF8F3D).setStroke()
arrowPath.stroke()
let head = NSBezierPath()
head.move(to: NSPoint(x: 868, y: topY(436)))
head.line(to: NSPoint(x: 812, y: topY(398)))
head.line(to: NSPoint(x: 820, y: topY(462)))
head.close()
color(0xFF8F3D).setFill()
head.fill()
NSGraphicsContext.restoreGraphicsState()
let arrowShine = NSBezierPath()
arrowShine.move(to: NSPoint(x: 678, y: topY(455)))
arrowShine.curve(to: NSPoint(x: 808, y: topY(443)), controlPoint1: NSPoint(x: 732, y: topY(420)), controlPoint2: NSPoint(x: 780, y: topY(421)))
arrowShine.lineWidth = 6
arrowShine.lineCapStyle = .round
color(0xFFD49A, 0.8).setStroke()
arrowShine.stroke()

// Hint pill under the Finder icon labels.
let hintText = "拖动 DayCue 到 Applications 完成安装"
let hintFont = NSFont.systemFont(ofSize: 27, weight: .semibold)
let hintAttributes: [NSAttributedString.Key: Any] = [.font: hintFont, .kern: 0.4]
let hintTextWidth = NSAttributedString(string: hintText, attributes: hintAttributes).size().width
let hintWidth = hintTextWidth + 76
let hintRect = NSRect(x: 768 - hintWidth / 2, y: topY(694), width: hintWidth, height: 58)
let hintPill = NSBezierPath(roundedRect: hintRect, xRadius: 29, yRadius: 29)
color(0xFFEFDA, 0.96).setFill()
hintPill.fill()
hintPill.lineWidth = 2
color(0xFFD3A8, 0.95).setStroke()
hintPill.stroke()
_ = drawTextCentered(hintText, centerX: 768, centerTop: topY(hintRect.midY + 1), font: hintFont, color: color(0xC25C12), kern: 0.4)

// Feature bullets under the panel.
let features: [(String, String, String, CGFloat)] = [
    ("calendar", "每日计划", "明确目标 · 专注执行", 384),
    ("bell.fill", "按时提醒", "到点主动提示 · 不抢焦点", 768),
    ("checkmark.circle.fill", "状态记录", "一次点击 · 真实记录", 1152)
]
for (symbol, title, subtitle, centerX) in features {
    let tileRect = NSRect(x: centerX - 142, y: topY(812), width: 62, height: 62)
    let tile = NSBezierPath(roundedRect: tileRect, xRadius: 18, yRadius: 18)
    color(0xFFF3E5, 0.92).setFill()
    tile.fill()
    tile.lineWidth = 2
    color(0xFFD9BA, 0.9).setStroke()
    tile.stroke()
    drawSymbol(symbol, in: tileRect.insetBy(dx: 14, dy: 14))
    _ = drawText(title, leftX: centerX - 64, top: 750, font: NSFont.systemFont(ofSize: 27, weight: .bold), color: color(0x3B2A2A))
    _ = drawText(subtitle, leftX: centerX - 64, top: 790, font: NSFont.systemFont(ofSize: 19, weight: .medium), color: color(0x8A7166))
}
for dividerX in [576.0, 960.0] {
    let divider = NSBezierPath()
    divider.move(to: NSPoint(x: dividerX, y: topY(752)))
    divider.line(to: NSPoint(x: dividerX, y: topY(814)))
    divider.lineWidth = 2
    color(0xE7CBB2, 0.85).setStroke()
    divider.stroke()
}

// Layered waves at the bottom.
func wave(fillHex: UInt32, alpha: CGFloat, topAt: (CGFloat) -> CGFloat) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: 0, y: 0))
    path.line(to: NSPoint(x: 0, y: topAt(0)))
    let steps = 80
    for step in 1...steps {
        let x = CGFloat(step) / CGFloat(steps) * CGFloat(width)
        path.line(to: NSPoint(x: x, y: topAt(x)))
    }
    path.line(to: NSPoint(x: CGFloat(width), y: 0))
    path.close()
    color(fillHex, alpha).setFill()
    path.fill()
}
wave(fillHex: 0xFFE2C0, alpha: 0.92) { x in
    78 + 16 * sin((x / 1536) * .pi * 1.7 + 0.4) + 7 * sin((x / 1536) * .pi * 4.1)
}
wave(fillHex: 0xFFD0A0, alpha: 0.94) { x in
    56 + 14 * sin((x / 1536) * .pi * 2.1 + 1.3) + 6 * sin((x / 1536) * .pi * 5.3 + 0.2)
}
wave(fillHex: 0xFFB878, alpha: 0.95) { x in
    34 + 12 * sin((x / 1536) * .pi * 1.5 + 2.2) + 5 * sin((x / 1536) * .pi * 4.6 + 0.7)
}
wave(fillHex: 0xFFA455, alpha: 0.9) { x in
    12 + 8 * sin((x / 1536) * .pi * 1.9 + 0.9)
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("cannot encode png") }
let url = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
try png.write(to: url)
print("wrote \(outputPath)")
