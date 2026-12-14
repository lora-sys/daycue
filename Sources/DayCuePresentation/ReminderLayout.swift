import AppKit
import CoreGraphics

struct ReminderTypography: Equatable {
    var brand: CGFloat
    var tag: CGFloat
    var title: CGFloat
    var time: CGFloat
    var question: CGFloat
    var done: CGFloat
    var hint: CGFloat
}

struct ReminderLayout: Equatable {
    enum Mode: Equatable {
        case horizontal
        case stacked
    }

    static let brandText = "DayCue"
    static let tagText = "现 在 开 始"
    static let questionText = "开始这项任务？"
    static let doneText = "开始专注"
    static let hintText = "点击任意处或按 Esc 关闭 · 3 秒后自动退场"

    let bounds: CGSize
    let mode: Mode
    let scale: CGFloat
    let typography: ReminderTypography
    let titleFontSize: CGFloat
    let titleLines: Int
    let brandFrame: CGRect
    let tagFrame: CGRect
    let titleFrame: CGRect
    let timeFrame: CGRect
    let questionFrame: CGRect
    let hintFrame: CGRect
    let characterFrame: CGRect
    let textBlockFrame: CGRect
    let ringCenter: CGPoint
    let ringRadius: CGFloat
    let particleBase: CGFloat
    let doneLabelFrame: CGRect
    let characterEnterOffset: CGSize
    let gradientStartPoint: CGPoint
    let glowStartPoint: CGPoint

    static func make(
        bounds: CGSize,
        title: String,
        timeText: String,
        reducedMotion: Bool
    ) -> ReminderLayout {
        let width = max(bounds.width, 1)
        let height = max(bounds.height, 1)
        let aspect = width / height
        let preferred: Mode = aspect >= 1.15 ? .horizontal : .stacked
        let first = compute(
            bounds: CGSize(width: width, height: height),
            title: title,
            timeText: timeText,
            reducedMotion: reducedMotion,
            mode: preferred
        )
        if preferred == .horizontal, !first.fits {
            return compute(
                bounds: CGSize(width: width, height: height),
                title: title,
                timeText: timeText,
                reducedMotion: reducedMotion,
                mode: .stacked
            ).layout
        }
        return first.layout
    }

    private static func compute(
        bounds: CGSize,
        title: String,
        timeText: String,
        reducedMotion: Bool,
        mode: Mode
    ) -> (layout: ReminderLayout, fits: Bool) {
        let width = bounds.width
        let height = bounds.height

        let base: ReminderTypography = reducedMotion
            ? ReminderTypography(brand: 15, tag: 14, title: 30, time: 16, question: 18, done: 20, hint: 12)
            : ReminderTypography(brand: 17, tag: 17, title: 48, time: 22, question: 23, done: 28, hint: 13)

        let scale: CGFloat
        switch (reducedMotion, mode) {
        case (true, _):
            scale = clamp(min(width / 720, height / 420), 0.7, 1.4)
        case (false, .horizontal):
            scale = clamp(height / 1440, 0.7, 1.6)
        case (false, .stacked):
            scale = clamp(min(width / 1080, height / 1920), 0.7, 1.6)
        }

        let typography = ReminderTypography(
            brand: roundHalf(base.brand * scale),
            tag: roundHalf(base.tag * scale),
            title: roundHalf(base.title * scale),
            time: roundHalf(base.time * scale),
            question: roundHalf(base.question * scale),
            done: roundHalf(base.done * scale),
            hint: roundHalf(base.hint * scale)
        )

        let brandH = singleLineHeight(brandText, font: brandFont(typography), kern: 0.6)
        let tagH = singleLineHeight(tagText, font: tagFont(typography), kern: 2.0)
        let timeH = singleLineHeight(timeText, font: timeFont(typography))
        let questionH = singleLineHeight(questionText, font: questionFont(typography))
        let hintH = singleLineHeight(hintText, font: hintFont(typography))
        let doneH = singleLineHeight(doneText, font: doneFont(typography))

        let gap1 = (reducedMotion ? 8 : 12) * scale
        let gap2 = (reducedMotion ? 8 : 12) * scale
        let gap3 = (reducedMotion ? 10 : 20) * scale
        let gap4 = (reducedMotion ? 8 : 12) * scale
        let textGaps = gap1 + gap2 + gap3 + gap4

        let safeTop = max(32, 44 * scale)
        let safeBottom = max(28, 44 * scale)
        let sideMargin: CGFloat = mode == .horizontal
            ? max(20, (reducedMotion ? 32 : 44) * scale)
            : clamp(width * 0.08, 24, 96)
        let brandWidth = max(120, 220 * scale)
        let brandFrame = CGRect(
            x: sideMargin,
            y: height - safeTop - brandH,
            width: brandWidth,
            height: brandH
        )

        let characterAspect: CGFloat = 344.0 / 320.0
        let ringRadius = clamp(44 * scale, 24, 72)
        let doneOffset = 54 * scale

        switch mode {
        case .horizontal:
            let boxWidth = min(width, 2600 * scale)
            let boxLeft = (width - boxWidth) / 2
            let textLeft = boxLeft + sideMargin
            let textRight = boxLeft + boxWidth - sideMargin
            let desiredCenter = boxLeft + boxWidth * (reducedMotion ? 0.35 : 0.34)
            let naturalMaxWidth = min(boxWidth * (reducedMotion ? 0.48 : 0.44), 700 * scale)
            let preferredCharHeight = height * (reducedMotion ? 0.70 : 0.66)
            var charH = min(preferredCharHeight, height - safeTop - safeBottom)
            charH = max(40, charH)
            var charW = charH * characterAspect
            let charCapWidth = boxWidth * 0.42
            if charW > charCapWidth {
                charW = charCapWidth
                charH = charW / characterAspect
            }
            let gapToText = max(reducedMotion ? 20 : 24, (reducedMotion ? 32 : 56) * scale)
            let minTextWidth = max(reducedMotion ? 180 : 200, (reducedMotion ? 240 : 300) * scale)
            let availableTextWidth = (textRight - charW) - gapToText - textLeft
            guard availableTextWidth >= minTextWidth else {
                return (emptyLayout(bounds: bounds, mode: mode, scale: scale, typography: typography, titleLines: 0, brandFrame: brandFrame), false)
            }
            let textMaxWidth = min(naturalMaxWidth, availableTextWidth)
            let columnX = clamp(
                desiredCenter - textMaxWidth / 2,
                textLeft,
                textRight - charW - gapToText - textMaxWidth
            )
            let fitted = fitTitle(title, maxWidth: textMaxWidth, baseSize: typography.title)
            let titleH = fitted.height
            let textTotal = tagH + gap1 + titleH + gap2 + timeH + gap3 + questionH + gap4 + hintH

            let charX = textRight - charW
            let charCenterY = height * 0.52
            let charY = clamp(charCenterY - charH / 2, safeBottom, height - safeTop - charH)
            let characterFrame = CGRect(x: charX, y: charY, width: charW, height: charH)

            let contentTop = clamp(height * 0.50 + textTotal / 2, safeBottom + textTotal, height - safeTop)
            let tagY = contentTop - tagH
            let titleY = tagY - gap1 - titleH
            let timeY = titleY - gap2 - timeH
            let questionY = timeY - gap3 - questionH
            let hintY = questionY - gap4 - hintH
            let tagFrame = CGRect(x: columnX, y: tagY, width: textMaxWidth, height: tagH)
            let titleFrame = CGRect(x: columnX, y: titleY, width: textMaxWidth, height: titleH)
            let timeFrame = CGRect(x: columnX, y: timeY, width: textMaxWidth, height: timeH)
            let questionFrame = CGRect(x: columnX, y: questionY, width: textMaxWidth, height: questionH)
            let hintFrame = CGRect(x: columnX, y: hintY, width: textMaxWidth, height: hintH)
            let textBlockFrame = CGRect(x: columnX, y: contentTop - textTotal, width: textMaxWidth, height: textTotal)

            let ringCenter = CGPoint(
                x: columnX + textMaxWidth / 2,
                y: clamp(height * (reducedMotion ? 0.55 : 0.56), safeBottom + ringRadius + doneOffset + doneH, height - safeTop - ringRadius)
            )
            let doneY = clamp(ringCenter.y - ringRadius - doneOffset - doneH / 2, safeBottom, height - safeTop - doneH)
            let doneLabelFrame = CGRect(x: columnX, y: doneY, width: textMaxWidth, height: doneH)
            let particleBase = fittedParticleBase(width: width, height: height, center: ringCenter)
            let charMidX = characterFrame.midX / width
            let layout = ReminderLayout(
                bounds: bounds,
                mode: mode,
                scale: scale,
                typography: typography,
                titleFontSize: fitted.size,
                titleLines: fitted.lines,
                brandFrame: brandFrame,
                tagFrame: tagFrame,
                titleFrame: titleFrame,
                timeFrame: timeFrame,
                questionFrame: questionFrame,
                hintFrame: hintFrame,
                characterFrame: characterFrame,
                textBlockFrame: textBlockFrame,
                ringCenter: ringCenter,
                ringRadius: ringRadius,
                particleBase: particleBase,
                doneLabelFrame: doneLabelFrame,
                characterEnterOffset: CGSize(width: 80 * scale, height: 0),
                gradientStartPoint: CGPoint(x: clamp(charMidX - 0.08, 0.25, 0.92), y: 0.56),
                glowStartPoint: CGPoint(x: clamp(charMidX - 0.02, 0.30, 0.95), y: 0.54)
            )
            return (layout, true)

        case .stacked:
            let textMaxWidth = min(width - 2 * sideMargin, 840 * scale)
            let columnX = (width - textMaxWidth) / 2
            let fitted = fitTitle(title, maxWidth: textMaxWidth, baseSize: typography.title)
            let titleH = fitted.height
            let textTotal = tagH + gap1 + titleH + gap2 + timeH + gap3 + questionH + gap4 + hintH

            let gapBetween = max(24, 48 * scale)
            let contentTop = brandFrame.minY - max(12, 18 * scale)
            let contentBottom = safeBottom
            var charH = min(height * 0.40, (width - 2 * sideMargin) / characterAspect)
            charH = max(40, charH)
            var charW = charH * characterAspect
            let availableHeight = contentTop - contentBottom
            let maxCharH = availableHeight - textTotal - gapBetween
            if maxCharH < charH {
                charH = max(0, maxCharH)
                charW = charH * characterAspect
            }
            let total = textTotal + gapBetween + charH
            let slack = max(0, availableHeight - total)
            let groupTop = contentTop - slack * 0.42

            let tagY = groupTop - tagH
            let titleY = tagY - gap1 - titleH
            let timeY = titleY - gap2 - timeH
            let questionY = timeY - gap3 - questionH
            let hintY = questionY - gap4 - hintH
            let tagFrame = CGRect(x: columnX, y: tagY, width: textMaxWidth, height: tagH)
            let titleFrame = CGRect(x: columnX, y: titleY, width: textMaxWidth, height: titleH)
            let timeFrame = CGRect(x: columnX, y: timeY, width: textMaxWidth, height: timeH)
            let questionFrame = CGRect(x: columnX, y: questionY, width: textMaxWidth, height: questionH)
            let hintFrame = CGRect(x: columnX, y: hintY, width: textMaxWidth, height: hintH)
            let textBlockFrame = CGRect(x: columnX, y: hintY, width: textMaxWidth, height: textTotal)

            let charY = hintY - gapBetween - charH
            let characterFrame = CGRect(x: (width - charW) / 2, y: charY, width: charW, height: charH)

            let ringCenter = CGPoint(x: width / 2, y: clamp(textBlockFrame.midY, safeBottom + ringRadius + doneOffset + doneH, contentTop))
            let doneY = clamp(ringCenter.y - ringRadius - doneOffset - doneH / 2, safeBottom, contentTop - doneH)
            let doneLabelFrame = CGRect(x: columnX, y: doneY, width: textMaxWidth, height: doneH)
            let particleBase = fittedParticleBase(width: width, height: height, center: ringCenter)
            let charMidY = characterFrame.midY / height
            let layout = ReminderLayout(
                bounds: bounds,
                mode: mode,
                scale: scale,
                typography: typography,
                titleFontSize: fitted.size,
                titleLines: fitted.lines,
                brandFrame: brandFrame,
                tagFrame: tagFrame,
                titleFrame: titleFrame,
                timeFrame: timeFrame,
                questionFrame: questionFrame,
                hintFrame: hintFrame,
                characterFrame: characterFrame,
                textBlockFrame: textBlockFrame,
                ringCenter: ringCenter,
                ringRadius: ringRadius,
                particleBase: particleBase,
                doneLabelFrame: doneLabelFrame,
                characterEnterOffset: CGSize(width: 0, height: -max(36, 64 * scale)),
                gradientStartPoint: CGPoint(x: 0.5, y: clamp(charMidY, 0.1, 0.9)),
                glowStartPoint: CGPoint(x: 0.5, y: clamp(charMidY, 0.1, 0.9))
            )
            return (layout, true)
        }
    }

    private static func fittedParticleBase(width: CGFloat, height: CGFloat, center: CGPoint) -> CGFloat {
        let edge = min(min(center.x, width - center.x), min(center.y, height - center.y))
        let wanted = min(width, height) * 0.25
        return max(12, min(wanted, edge / 1.46))
    }

    private static func emptyLayout(
        bounds: CGSize,
        mode: Mode,
        scale: CGFloat,
        typography: ReminderTypography,
        titleLines: Int,
        brandFrame: CGRect
    ) -> ReminderLayout {
        ReminderLayout(
            bounds: bounds,
            mode: mode,
            scale: scale,
            typography: typography,
            titleFontSize: typography.title * 0.6,
            titleLines: titleLines,
            brandFrame: brandFrame,
            tagFrame: .zero,
            titleFrame: .zero,
            timeFrame: .zero,
            questionFrame: .zero,
            hintFrame: .zero,
            characterFrame: .zero,
            textBlockFrame: .zero,
            ringCenter: .zero,
            ringRadius: 0,
            particleBase: 0,
            doneLabelFrame: .zero,
            characterEnterOffset: .zero,
            gradientStartPoint: CGPoint(x: 0.7, y: 0.56),
            glowStartPoint: CGPoint(x: 0.76, y: 0.54)
        )
    }

    static func brandFont(_ typography: ReminderTypography) -> NSFont {
        .systemFont(ofSize: typography.brand, weight: .semibold)
    }

    static func tagFont(_ typography: ReminderTypography) -> NSFont {
        .systemFont(ofSize: typography.tag, weight: .medium)
    }

    static func titleFont(_ size: CGFloat) -> NSFont {
        .systemFont(ofSize: size, weight: .bold)
    }

    static func timeFont(_ typography: ReminderTypography) -> NSFont {
        .monospacedDigitSystemFont(ofSize: typography.time, weight: .medium)
    }

    static func questionFont(_ typography: ReminderTypography) -> NSFont {
        .systemFont(ofSize: typography.question, weight: .medium)
    }

    static func doneFont(_ typography: ReminderTypography) -> NSFont {
        .systemFont(ofSize: typography.done, weight: .semibold)
    }

    static func hintFont(_ typography: ReminderTypography) -> NSFont {
        .systemFont(ofSize: typography.hint, weight: .regular)
    }

    private static func fitTitle(_ title: String, maxWidth: CGFloat, baseSize: CGFloat) -> (size: CGFloat, height: CGFloat, lines: Int) {
        let measureWidth = max(40, maxWidth - 4)
        for factor in [1.0, 0.9, 0.8, 0.7, 0.6] as [CGFloat] {
            let size = baseSize * factor
            let font = titleFont(size)
            let lineH = lineHeight(font)
            let height = wrappedHeight(title, font: font, maxWidth: measureWidth)
            let lines = max(1, Int(ceil((height - 8) / max(lineH, 1))))
            if lines <= 2 {
                return (size, max(height, lineH + 4), lines)
            }
        }
        let size = baseSize * 0.6
        let font = titleFont(size)
        let lineH = lineHeight(font)
        let height = wrappedHeight(title, font: font, maxWidth: measureWidth)
        let lines = min(3, max(1, Int(ceil((height - 8) / max(lineH, 1)))))
        return (size, min(height, lineH * CGFloat(lines) + 6), lines)
    }

    private static func singleLineHeight(_ text: String, font: NSFont, kern: CGFloat = 0) -> CGFloat {
        var attributes: [NSAttributedString.Key: Any] = [.font: font]
        if kern != 0 {
            attributes[.kern] = kern
        }
        return ceil(NSAttributedString(string: text, attributes: attributes).size().height) + 2
    }

    private static func wrappedHeight(_ text: String, font: NSFont, maxWidth: CGFloat) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.alignment = .left
        style.lineBreakMode = .byCharWrapping
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: style]
        let rect = NSAttributedString(string: text, attributes: attributes).boundingRect(
            with: NSSize(width: max(1, maxWidth), height: 20_000),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return ceil(rect.height) + 8
    }

    private static func lineHeight(_ font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender + font.leading)
    }

    private static func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        if upper < lower { return lower }
        return min(max(value, lower), upper)
    }

    private static func roundHalf(_ value: CGFloat) -> CGFloat {
        (value * 2).rounded() / 2
    }
}
