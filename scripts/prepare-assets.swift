#!/usr/bin/swift
import AppKit
import CoreGraphics
import Foundation

// Regenerates app icon and character artwork from the design drafts in design/.
// Usage: swift scripts/prepare-assets.swift [outputDir]

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let designDir = root.appendingPathComponent("design")
let outDir = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    : root.appendingPathComponent("Resources/Assets", isDirectory: true)
let charsDir = outDir.appendingPathComponent("Characters", isDirectory: true)

try FileManager.default.createDirectory(at: charsDir, withIntermediateDirectories: true)

func loadImage(_ name: String) -> CGImage {
    let url = designDir.appendingPathComponent(name)
    guard let ns = NSImage(contentsOf: url),
          let cg = ns.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("cannot load \(url.path)")
    }
    return cg
}

func writePNG(_ image: CGImage, to url: URL) {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("cannot encode \(url.path)")
    }
    try? FileManager.default.removeItem(at: url)
    try! data.write(to: url)
}

func crop(_ source: CGImage, _ x: Int, _ y: Int, _ w: Int, _ h: Int, name: String) {
    let rect = CGRect(x: x, y: y, width: w, height: h)
    guard let cropped = source.cropping(to: rect) else {
        fatalError("crop out of bounds: \(name) \(rect)")
    }
    writePNG(cropped, to: charsDir.appendingPathComponent(name + ".png"))
    print("  \(name).png \(cropped.width)x\(cropped.height)")
}

// MARK: - App icon (design/06-app-icon.png)
// The draft is a fully opaque 1254px canvas with a rounded cream plate drawn
// inside a white background. Keep the draft's composition and key out the
// white corners so the .icns shows the rounded plate on a transparent canvas.

let iconDraft = loadImage("06-app-icon.png")
let iconSize = 1024
guard let iconCtx = CGContext(
    data: nil,
    width: iconSize,
    height: iconSize,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { fatalError("cannot create icon context") }

let draftW = CGFloat(iconDraft.width)
let draftH = CGFloat(iconDraft.height)
let scale = CGFloat(iconSize) / draftW
// Plate bounds measured on the 1254px draft (top-left origin).
let plateX: CGFloat = 120
let plateTop: CGFloat = 116
let plateW: CGFloat = 1002
let plateH: CGFloat = 1066
let plateRadius: CGFloat = 264
let plateRect = CGRect(
    x: plateX * scale,
    y: (draftH - (plateTop + plateH)) * scale,
    width: plateW * scale,
    height: plateH * scale
)
let platePath = CGPath(
    roundedRect: plateRect,
    cornerWidth: plateRadius * scale,
    cornerHeight: plateRadius * scale,
    transform: nil
)
iconCtx.interpolationQuality = .high
iconCtx.addPath(platePath)
iconCtx.clip()
iconCtx.draw(iconDraft, in: CGRect(x: 0, y: 0, width: iconSize, height: iconSize))
guard let iconImage = iconCtx.makeImage() else { fatalError("cannot render icon") }
writePNG(iconImage, to: outDir.appendingPathComponent("AppIcon-1024.png"))
print("  AppIcon-1024.png 1024x1024")

// MARK: - Character pack (design/04-character-kurisu.png)

let sheet = loadImage("04-character-kurisu.png")
print("  source sheet: \(sheet.width)x\(sheet.height)")

// Hero bust without the signature block (used in the Today banner and fullscreen reminder).
crop(sheet, 160, 88, 344, 320, name: "character-hero")
// Four common poses: default, think, read, remind.
crop(sheet, 884, 131, 176, 170, name: "character-default")
crop(sheet, 1070, 131, 174, 170, name: "character-think")
crop(sheet, 884, 335, 176, 166, name: "character-read")
crop(sheet, 1070, 335, 174, 166, name: "character-remind")
// Expression strip: 12 tiles in a single row.
let expressionCenters: [(String, Int)] = [
    ("expression-default", 84),
    ("expression-smile", 213),
    ("expression-surprise", 333),
    ("expression-doubt", 458),
    ("expression-think", 581),
    ("expression-focus", 706),
    ("expression-ok", 834),
    ("expression-deny", 960),
    ("expression-helpless", 1086),
    ("expression-happy", 1210),
    ("expression-shy", 1334),
    ("expression-pensive", 1468)
]
for (name, center) in expressionCenters {
    crop(sheet, center - 50, 584, 100, 138, name: name)
}

print("assets written to \(outDir.path)")
