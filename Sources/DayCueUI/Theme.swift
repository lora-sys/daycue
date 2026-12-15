import DayCueDomain
import SwiftUI

public enum DayCueTheme {
    // Design tokens from design/03-reminder-storyboard.png: 奶白 #FFF7EF · 暖橘 #FF8A3D · 深棕 #3B2A2A
    public static let cream = Color(hex: 0xFFF7EF)
    public static let canvasTop = Color(hex: 0xFDF7F0)
    public static let canvasBottom = Color(hex: 0xFBEFE3)
    public static let surface = Color(hex: 0xFFFDF9)
    public static let surfaceRow = Color(hex: 0xFFFFFF)
    public static let surfaceMuted = Color(hex: 0xF8EFE5)
    public static let orange = Color(hex: 0xFF8A3D)
    public static let orangeDeep = Color(hex: 0xD9621A)
    public static let orangeSoft = Color(hex: 0xFFEBD9)
    public static let orangeTint = Color(hex: 0xFFF2E4)
    public static let ink = Color(hex: 0x3B2A2A)
    public static let inkSecondary = Color(hex: 0x8A7166)
    public static let line = Color(hex: 0xF1E2D5)
    public static let lineStrong = Color(hex: 0xE2CEBD)
    public static let brown = Color(hex: 0x8B5A2B)
    public static let completed = Color(hex: 0x3F8A5A)
    public static let completedBackground = Color(hex: 0xE7F4EB)
    public static let incomplete = Color(hex: 0xB4533A)
    public static let incompleteBackground = Color(hex: 0xFBE9E2)
    public static let skipped = Color(hex: 0x7C6A60)
    public static let skippedBackground = Color(hex: 0xF2EAE3)
    public static let warning = Color(hex: 0xB4532A)
    public static let warningBackground = Color(hex: 0xFFF1E4)
    public static let danger = Color(hex: 0xC0392B)

    // Warm liquid-glass layer tokens: cream base, amber glow, white specular rim.
    public static let glassEdge = Color(hex: 0xF0D9C5)
    public static let glassShadow = Color(hex: 0xB9773E)
    public static let glassDeepShadow = Color(hex: 0x3B2A2A)
    public static let auroraPeach = Color(hex: 0xFFCDA3)
    public static let auroraRose = Color(hex: 0xFFD5CF)
    public static let auroraGold = Color(hex: 0xFFE8B9)
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

public extension TaskStatus {
    var foregroundColor: Color {
        switch self {
        case .pending: DayCueTheme.inkSecondary
        case .completed: DayCueTheme.completed
        case .incomplete: DayCueTheme.incomplete
        case .skipped: DayCueTheme.skipped
        }
    }

    var backgroundColor: Color {
        switch self {
        case .pending: DayCueTheme.surfaceMuted
        case .completed: DayCueTheme.completedBackground
        case .incomplete: DayCueTheme.incompleteBackground
        case .skipped: DayCueTheme.skippedBackground
        }
    }

    var systemImage: String {
        switch self {
        case .pending: "circle"
        case .completed: "checkmark"
        case .incomplete: "xmark"
        case .skipped: "forward.end.fill"
        }
    }
}
