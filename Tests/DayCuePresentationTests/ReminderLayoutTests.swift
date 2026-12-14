import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import DayCuePresentation
import DayCueDomain

@Suite("Fullscreen reminder responsive layout", .serialized)
@MainActor
struct ReminderLayoutTests {
    static let timeText = "09:00–10:00  ·  预计 1 小时"

    static let titles: [(name: String, value: String)] = [
        ("short", "写周报"),
        ("medium", "与设计团队评审第二季度产品路线图并确认下周发布计划"),
        ("longCJK", String(repeating: "整理并确认产品发布前的各项验收清单与风险记录，", count: 6)),
        ("longLatin", String(repeating: "QuarterlyRoadmapReviewAndReleaseReadinessChecklist", count: 3))
    ]

    struct ScreenCase {
        let name: String
        let size: CGSize
        let mode: ReminderLayout.Mode
    }

    static let screens: [ScreenCase] = [
        ScreenCase(name: "1080p landscape", size: CGSize(width: 1920, height: 1080), mode: .horizontal),
        ScreenCase(name: "1440p landscape", size: CGSize(width: 2560, height: 1440), mode: .horizontal),
        ScreenCase(name: "4K landscape", size: CGSize(width: 3840, height: 2160), mode: .horizontal),
        ScreenCase(name: "laptop 1366x768", size: CGSize(width: 1366, height: 768), mode: .horizontal),
        ScreenCase(name: "laptop 1280x800", size: CGSize(width: 1280, height: 800), mode: .horizontal),
        ScreenCase(name: "ultrawide 3440x1440", size: CGSize(width: 3440, height: 1440), mode: .horizontal),
        ScreenCase(name: "super ultrawide 5120x1440", size: CGSize(width: 5120, height: 1440), mode: .horizontal),
        ScreenCase(name: "wide 2560x1080", size: CGSize(width: 2560, height: 1080), mode: .horizontal),
        ScreenCase(name: "portrait 1080x1920", size: CGSize(width: 1080, height: 1920), mode: .stacked),
        ScreenCase(name: "portrait 800x1280", size: CGSize(width: 800, height: 1280), mode: .stacked),
        ScreenCase(name: "portrait 1440x2560", size: CGSize(width: 1440, height: 2560), mode: .stacked),
        ScreenCase(name: "portrait 1200x1600", size: CGSize(width: 1200, height: 1600), mode: .stacked),
        ScreenCase(name: "square 1024x1024", size: CGSize(width: 1024, height: 1024), mode: .stacked)
    ]

    @Test func layoutsFitAcrossScreensAndTitles() {
        for screen in Self.screens {
            for title in Self.titles {
                let layout = ReminderLayout.make(
                    bounds: screen.size,
                    title: title.value,
                    timeText: Self.timeText,
                    reducedMotion: false
                )
                verify(
                    layout,
                    size: screen.size,
                    reducedMotion: false,
                    label: "\(screen.name) / \(title.name)"
                )
                #expect(layout.mode == screen.mode, "\(screen.name) should use \(screen.mode) mode")
            }
        }
    }

    @Test func reducedMotionLayoutsFit() {
        let sizes: [(String, CGSize, ReminderLayout.Mode)] = [
            ("reduced 720x420", CGSize(width: 720, height: 420), .horizontal),
            ("reduced small landscape 452x312", CGSize(width: 452, height: 312), .horizontal),
            ("reduced small portrait 352x420", CGSize(width: 352, height: 420), .stacked),
            ("reduced wide 1600x900", CGSize(width: 1600, height: 900), .horizontal)
        ]
        for (name, size, mode) in sizes {
            for title in Self.titles {
                let layout = ReminderLayout.make(
                    bounds: size,
                    title: title.value,
                    timeText: "09:00–09:05  ·  预计 5 分钟",
                    reducedMotion: true
                )
                verify(layout, size: size, reducedMotion: true, label: "\(name) / \(title.name)")
                #expect(layout.mode == mode, "\(name) should use \(mode) mode")
                if name == "reduced 720x420" {
                    #expect(layout.typography.title == 30, "reduced 720x420 keeps the 30pt title")
                }
                if name == "reduced wide 1600x900" {
                    #expect(layout.typography.title == 42, "reduced wide scales title to 42pt")
                }
            }
        }
    }

    @Test func longTitlesShrinkAndNeverExceedThreeLines() {
        for screen in Self.screens {
            let short = ReminderLayout.make(
                bounds: screen.size,
                title: "写周报",
                timeText: Self.timeText,
                reducedMotion: false
            )
            let long = ReminderLayout.make(
                bounds: screen.size,
                title: Self.titles[2].value,
                timeText: Self.timeText,
                reducedMotion: false
            )
            #expect(short.titleFontSize == short.typography.title, "\(screen.name) short title keeps base size")
            #expect(short.titleLines == 1, "\(screen.name) short title stays on one line")
            #expect(long.titleFontSize <= short.titleFontSize, "\(screen.name) long title shrinks")
            #expect(long.titleLines >= 2, "\(screen.name) long title wraps")
            #expect(long.titleLines <= 3, "\(screen.name) long title capped at three lines")
            #expect(long.titleFrame.height >= short.titleFrame.height - 0.5, "\(screen.name) wrapped title is taller")
        }
    }

    @Test func fontsScaleWithScreenSize() {
        let landscape: [(String, CGSize)] = [
            ("1366x768", CGSize(width: 1366, height: 768)),
            ("1920x1080", CGSize(width: 1920, height: 1080)),
            ("2560x1440", CGSize(width: 2560, height: 1440)),
            ("3840x2160", CGSize(width: 3840, height: 2160))
        ]
        var previousTitle: CGFloat = 0
        var previousChar: CGFloat = 0
        for (name, size) in landscape {
            let layout = ReminderLayout.make(bounds: size, title: "写周报", timeText: Self.timeText, reducedMotion: false)
            #expect(layout.typography.title >= previousTitle, "\(name) title font grows with screen")
            #expect(layout.characterFrame.height >= previousChar - 0.5, "\(name) character grows with screen")
            previousTitle = layout.typography.title
            previousChar = layout.characterFrame.height
        }
        #expect(previousTitle == 72, "4K title reaches the scaled ceiling")

        let portrait: [(String, CGSize)] = [
            ("800x1280", CGSize(width: 800, height: 1280)),
            ("1080x1920", CGSize(width: 1080, height: 1920)),
            ("1440x2560", CGSize(width: 1440, height: 2560))
        ]
        previousTitle = 0
        previousChar = 0
        for (name, size) in portrait {
            let layout = ReminderLayout.make(bounds: size, title: "写周报", timeText: Self.timeText, reducedMotion: false)
            #expect(layout.mode == .stacked, "\(name) uses stacked layout")
            #expect(layout.typography.title >= previousTitle, "\(name) title font grows with screen")
            #expect(layout.characterFrame.height >= previousChar - 0.5, "\(name) character grows with screen")
            previousTitle = layout.typography.title
            previousChar = layout.characterFrame.height
        }
    }

    @Test func ultrawideKeepsCompositionScale() {
        let standard = ReminderLayout.make(
            bounds: CGSize(width: 2560, height: 1440),
            title: "写周报",
            timeText: Self.timeText,
            reducedMotion: false
        )
        let ultrawide = ReminderLayout.make(
            bounds: CGSize(width: 5120, height: 1440),
            title: "写周报",
            timeText: Self.timeText,
            reducedMotion: false
        )
        #expect(ultrawide.mode == .horizontal)
        #expect(abs(ultrawide.characterFrame.height - standard.characterFrame.height) < 0.5)
        #expect(abs(ultrawide.typography.title - standard.typography.title) < 0.01)
        #expect(ultrawide.titleFrame.width == standard.titleFrame.width)
        let leftGap = ultrawide.textBlockFrame.minX - ultrawide.brandFrame.minX
        #expect(leftGap > 200, "ultrawide content is inset from the edge instead of stretched")
    }

    @Test func viewAppliesLayoutAndAdaptsOnResize() {
        let prompt = StartPrompt(
            date: "2026-12-14",
            taskID: UUID(),
            title: Self.titles[1].value,
            startMinute: 540,
            endMinute: 600
        )
        let view = ReminderAnimationView(
            frame: NSRect(x: 0, y: 0, width: 2560, height: 1440),
            prompt: prompt,
            reducedMotion: false
        )
        view.layout()
        assertView(view, matches: ReminderLayout.make(
            bounds: CGSize(width: 2560, height: 1440),
            title: prompt.title,
            timeText: "09:00–10:00  ·  预计 1 小时",
            reducedMotion: false
        ), label: "landscape")

        view.frame = NSRect(x: 0, y: 0, width: 800, height: 1280)
        view.layout()
        assertView(view, matches: ReminderLayout.make(
            bounds: CGSize(width: 800, height: 1280),
            title: prompt.title,
            timeText: "09:00–10:00  ·  预计 1 小时",
            reducedMotion: false
        ), label: "portrait resize")

        let reducedView = ReminderAnimationView(
            frame: NSRect(x: 0, y: 0, width: 720, height: 420),
            prompt: prompt,
            reducedMotion: true
        )
        reducedView.layout()
        assertView(reducedView, matches: ReminderLayout.make(
            bounds: CGSize(width: 720, height: 420),
            title: prompt.title,
            timeText: "09:00–10:00  ·  预计 1 小时",
            reducedMotion: true
        ), label: "reduced motion")
    }

    @Test func rendersPreviewImagesWhenDirectoryIsSet() throws {
        guard let path = ProcessInfo.processInfo.environment["DAYCUE_LAYOUT_PREVIEW_DIR"], !path.isEmpty else {
            return
        }
        let directory = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let assets = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/Assets/Characters", isDirectory: true)
        if FileManager.default.fileExists(atPath: assets.path) {
            CharacterLibrary.overrideResourceDirectory = assets
        }
        _ = NSApplication.shared

        let medium = Self.titles[1].value
        let long = Self.titles[2].value
        let cases: [(name: String, size: CGSize, title: String, reduced: Bool)] = [
            ("landscape-2560x1440", CGSize(width: 2560, height: 1440), medium, false),
            ("landscape-1920x1080", CGSize(width: 1920, height: 1080), medium, false),
            ("landscape-1280x800", CGSize(width: 1280, height: 800), medium, false),
            ("landscape-4k-long", CGSize(width: 3840, height: 2160), long, false),
            ("ultrawide-3440x1440", CGSize(width: 3440, height: 1440), medium, false),
            ("ultrawide-5120x1440", CGSize(width: 5120, height: 1440), medium, false),
            ("square-1024x1024", CGSize(width: 1024, height: 1024), medium, false),
            ("portrait-800x1280", CGSize(width: 800, height: 1280), medium, false),
            ("portrait-800x1280-long", CGSize(width: 800, height: 1280), long, false),
            ("portrait-1080x1920", CGSize(width: 1080, height: 1920), medium, false),
            ("portrait-1440x2560", CGSize(width: 1440, height: 2560), medium, false),
            ("reduced-720x420", CGSize(width: 720, height: 420), medium, true)
        ]
        var failures: [String] = []
        for item in cases {
            let prompt = StartPrompt(
                date: "2026-12-14",
                taskID: UUID(),
                title: item.title,
                startMinute: 540,
                endMinute: 600
            )
            let view = ReminderAnimationView(
                frame: NSRect(origin: .zero, size: item.size),
                prompt: prompt,
                reducedMotion: item.reduced
            )
            view.layout()
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                failures.append("\(item.name): no bitmap rep")
                continue
            }
            view.cacheDisplay(in: view.bounds, to: rep)
            guard let data = rep.representation(using: .png, properties: [:]) else {
                failures.append("\(item.name): png encode failed")
                continue
            }
            try data.write(to: directory.appendingPathComponent("\(item.name).png"))
        }
        #expect(failures.isEmpty, "preview render failures: \(failures)")
    }

    private func verify(
        _ layout: ReminderLayout,
        size: CGSize,
        reducedMotion: Bool,
        label: String
    ) {
        let bounds = CGRect(origin: .zero, size: size)
        let tolerance: CGFloat = 0.6

        let frames: [(String, CGRect)] = [
            ("brand", layout.brandFrame),
            ("tag", layout.tagFrame),
            ("title", layout.titleFrame),
            ("time", layout.timeFrame),
            ("question", layout.questionFrame),
            ("hint", layout.hintFrame),
            ("character", layout.characterFrame),
            ("textBlock", layout.textBlockFrame),
            ("doneLabel", layout.doneLabelFrame)
        ]
        for (name, frame) in frames {
            #expect(frame.width > 0 && frame.height > 0, "\(label): \(name) frame has area")
            #expect(
                frame.minX >= -tolerance && frame.minY >= -tolerance
                    && frame.maxX <= bounds.width + tolerance && frame.maxY <= bounds.height + tolerance,
                "\(label): \(name) frame \(frame) stays inside \(size)"
            )
            #expect(frame.minX.isFinite && frame.minY.isFinite && frame.width.isFinite && frame.height.isFinite, "\(label): \(name) finite")
        }

        // Text column: identical x/width, stacked top-down without overlap.
        let textFrames: [(String, CGRect)] = [
            ("tag", layout.tagFrame),
            ("title", layout.titleFrame),
            ("time", layout.timeFrame),
            ("question", layout.questionFrame),
            ("hint", layout.hintFrame)
        ]
        for (name, frame) in textFrames {
            #expect(abs(frame.minX - layout.textBlockFrame.minX) < tolerance, "\(label): \(name) aligned to column")
            #expect(abs(frame.width - layout.textBlockFrame.width) < tolerance, "\(label): \(name) shares column width")
            #expect(
                frame.minY >= layout.textBlockFrame.minY - tolerance && frame.maxY <= layout.textBlockFrame.maxY + tolerance,
                "\(label): \(name) inside text block"
            )
        }
        for index in 0..<(textFrames.count - 1) {
            let upper = textFrames[index]
            let lower = textFrames[index + 1]
            #expect(
                upper.1.minY >= lower.1.maxY + 0.5,
                "\(label): \(upper.0) above \(lower.0) without overlap"
            )
        }

        // Title typography bounds.
        #expect(layout.titleFontSize <= layout.typography.title + 0.01, "\(label): title font <= base")
        #expect(layout.titleFontSize >= layout.typography.title * 0.6 - 0.01, "\(label): title font >= 60% base")
        #expect((1...3).contains(layout.titleLines), "\(label): title line count 1...3")

        // Text block clear of brand, character and done label.
        #expect(!layout.brandFrame.intersects(layout.textBlockFrame), "\(label): brand clear of text block")
        #expect(!layout.brandFrame.intersects(layout.characterFrame), "\(label): brand clear of character")
        #expect(!layout.doneLabelFrame.intersects(layout.characterFrame), "\(label): done label clear of character")

        switch layout.mode {
        case .horizontal:
            #expect(
                layout.textBlockFrame.maxX <= layout.characterFrame.minX - 1,
                "\(label): horizontal text sits left of character"
            )
            #expect(
                layout.characterFrame.maxX <= bounds.width,
                "\(label): character right edge inside screen"
            )
            #expect(layout.characterEnterOffset.width > 0 && layout.characterEnterOffset.height == 0, "\(label): horizontal entry slides in from the right")
        case .stacked:
            #expect(
                layout.characterFrame.maxY <= layout.textBlockFrame.minY - 1,
                "\(label): stacked character sits below text"
            )
            #expect(abs(layout.characterFrame.midX - bounds.width / 2) < 1, "\(label): stacked character centered")
            #expect(layout.characterEnterOffset.width == 0 && layout.characterEnterOffset.height < 0, "\(label): stacked entry rises from below")
        }

        // Character keeps its artwork aspect ratio.
        let aspect = layout.characterFrame.width / max(layout.characterFrame.height, 1)
        #expect(abs(aspect - 344.0 / 320.0) < 0.005, "\(label): character aspect preserved")
        #expect(layout.characterFrame.height >= 40, "\(label): character stays visible")

        // Ring system stays inside the panel, including the furthest expanding ring.
        #expect(layout.ringCenter.x >= 0 && layout.ringCenter.x <= bounds.width, "\(label): ring center x inside")
        #expect(layout.ringCenter.y >= 0 && layout.ringCenter.y <= bounds.height, "\(label): ring center y inside")
        #expect(layout.ringRadius >= 24 - tolerance && layout.ringRadius <= 72 + tolerance, "\(label): ring radius scaled")
        let maxRing = layout.particleBase * 1.46
        #expect(layout.particleBase > 0, "\(label): particle base positive")
        #expect(layout.ringCenter.x - maxRing >= -tolerance, "\(label): outer ring left inside")
        #expect(layout.ringCenter.x + maxRing <= bounds.width + tolerance, "\(label): outer ring right inside")
        #expect(layout.ringCenter.y - maxRing >= -tolerance, "\(label): outer ring bottom inside")
        #expect(layout.ringCenter.y + maxRing <= bounds.height + tolerance, "\(label): outer ring top inside")
        #expect(layout.ringCenter.y - layout.ringRadius >= -tolerance, "\(label): done ring bottom inside")
        #expect(layout.ringCenter.y + layout.ringRadius <= bounds.height + tolerance, "\(label): done ring top inside")

        // Gradient focal points stay on the unit square.
        for point in [layout.gradientStartPoint, layout.glowStartPoint] {
            #expect(point.x >= 0 && point.x <= 1 && point.y >= 0 && point.y <= 1, "\(label): gradient point on unit square")
        }

        // Typography stays legible and ordered.
        let t = layout.typography
        #expect(t.title > t.question && t.question > t.hint, "\(label): title > question > hint")
        #expect(t.title > t.time && t.time > t.hint, "\(label): title > time > hint")
        #expect(t.hint >= 8, "\(label): hint stays legible")
    }

    private func assertView(_ view: ReminderAnimationView, matches model: ReminderLayout, label: String) {
        let labels = view.subviews.compactMap { $0 as? NSTextField }
        let characters = view.subviews.compactMap { $0 as? CharacterPortraitView }
        #expect(characters.count == 1, "\(label): one character view")
        if let character = characters.first {
            #expect(abs(character.frame.minX - model.characterFrame.minX) < 0.6, "\(label): character x applied")
            #expect(abs(character.frame.minY - model.characterFrame.minY) < 0.6, "\(label): character y applied")
            #expect(abs(character.frame.width - model.characterFrame.width) < 0.6, "\(label): character width applied")
            #expect(abs(character.frame.height - model.characterFrame.height) < 0.6, "\(label): character height applied")
        }
        let expected: [(String, CGRect)] = [
            (ReminderLayout.tagText, model.tagFrame),
            (ReminderLayout.questionText, model.questionFrame),
            (ReminderLayout.hintText, model.hintFrame),
            (ReminderLayout.brandText, model.brandFrame),
            (ReminderLayout.doneText, model.doneLabelFrame)
        ]
        let timePrefix = "09:00–10:00"
        let titleText = view.prompt.title
        for (needle, frame) in expected where !needle.isEmpty {
            if needle == ReminderLayout.brandText, let brand = labels.first(where: { $0.stringValue == ReminderLayout.brandText }) {
                assertFrame(brand, frame, "\(label): brand")
            } else if let field = labels.first(where: { $0.stringValue == needle }) {
                assertFrame(field, frame, "\(label): \(needle)")
            } else {
                Issue.record("\(label): missing label \(needle)")
            }
        }
        if let title = labels.first(where: { $0.stringValue == titleText }) {
            assertFrame(title, model.titleFrame, "\(label): title")
            #expect(title.maximumNumberOfLines == max(1, model.titleLines), "\(label): title line limit applied")
            if let font = title.attributedStringValue.attribute(.font, at: 0, effectiveRange: nil) as? NSFont {
                #expect(abs(font.pointSize - model.titleFontSize) < 0.01, "\(label): title font size applied")
            } else {
                Issue.record("\(label): title font missing")
            }
        } else {
            Issue.record("\(label): missing title label")
        }
        if let time = labels.first(where: { $0.stringValue.hasPrefix(timePrefix) }) {
            assertFrame(time, model.timeFrame, "\(label): time")
        } else {
            Issue.record("\(label): missing time label")
        }
    }

    private func assertFrame(_ view: NSView, _ expected: CGRect, _ label: String) {
        #expect(abs(view.frame.minX - expected.minX) < 0.6, "\(label) x applied")
        #expect(abs(view.frame.minY - expected.minY) < 0.6, "\(label) y applied")
        #expect(abs(view.frame.width - expected.width) < 0.6, "\(label) width applied")
        #expect(abs(view.frame.height - expected.height) < 0.6, "\(label) height applied")
    }
}
