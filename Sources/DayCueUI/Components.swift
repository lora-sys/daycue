import DayCueDomain
import SwiftUI

public struct BannerView: View {
    public enum Style {
        case info
        case warning
        case danger
        case success

        var tint: Color {
            switch self {
            case .info: DayCueTheme.orangeDeep
            case .warning: DayCueTheme.warning
            case .danger: DayCueTheme.danger
            case .success: DayCueTheme.completed
            }
        }

        var background: Color {
            switch self {
            case .info: DayCueTheme.orangeSoft
            case .warning: DayCueTheme.warningBackground
            case .danger: Color(hex: 0xFCEBE8)
            case .success: DayCueTheme.completedBackground
            }
        }

        var icon: String {
            switch self {
            case .info: "info.circle.fill"
            case .warning: "exclamationmark.triangle.fill"
            case .danger: "xmark.octagon.fill"
            case .success: "checkmark.circle.fill"
            }
        }
    }

    let style: Style
    let text: String
    var actionTitle: String?
    var action: (() -> Void)?

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: style.icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(style.tint)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(DayCueTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(style.tint)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(style.background)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(style.tint.opacity(0.22), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

public struct DayCuePrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        DayCueButtonBody(configuration: configuration, kind: .primary)
    }
}

public struct DayCueSecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        DayCueButtonBody(configuration: configuration, kind: .secondary)
    }
}

private struct DayCueButtonBody: View {
    enum Kind {
        case primary
        case secondary
    }

    let configuration: ButtonStyleConfiguration
    let kind: Kind
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var hover = HoverModel()

    var body: some View {
        configuration.label
            .font(.system(size: kind == .primary ? 13.5 : 13, weight: kind == .primary ? .semibold : .medium))
            .foregroundStyle(foreground)
            .padding(.horizontal, kind == .primary ? 17 : 14)
            .frame(height: kind == .primary ? 36 : 34)
            .background(background)
            .overlay(rim)
            .opacity(isEnabled ? 1 : (kind == .primary ? 1 : 0.68))
            .scaleEffect(scale)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: hover.hovering)
            .contentShape(RoundedRectangle(cornerRadius: kind == .primary ? 11 : 10, style: .continuous))
            .onHover { hover.hovering = $0 }
    }

    private var foreground: Color {
        if kind == .primary { return .white }
        return isEnabled ? DayCueTheme.ink : DayCueTheme.inkSecondary.opacity(0.6)
    }

    private var scale: CGFloat {
        guard !reduceMotion else { return 1 }
        if configuration.isPressed { return 0.975 }
        return hover.hovering && isEnabled ? 1.015 : 1
    }

    @ViewBuilder
    private var background: some View {
        if kind == .primary {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isEnabled
                            ? (hover.hovering
                                ? [Color(hex: 0xFFA65C), Color(hex: 0xFF8F45), Color(hex: 0xFB7F2E)]
                                : [Color(hex: 0xFF9B4F), DayCueTheme.orange, Color(hex: 0xF87A2A)])
                            : [DayCueTheme.orange.opacity(0.36), DayCueTheme.orange.opacity(0.30)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.34), Color.white.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                )
                .shadow(
                    color: DayCueTheme.orange.opacity(isEnabled ? (hover.hovering ? 0.38 : 0.28) : 0),
                    radius: hover.hovering ? 11 : 8,
                    x: 0,
                    y: hover.hovering ? 5 : 4
                )
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: configuration.isPressed
                            ? [DayCueTheme.surfaceMuted, DayCueTheme.surfaceMuted.opacity(0.9)]
                            : hover.hovering
                                ? [Color.white.opacity(0.94), Color(hex: 0xFFF8F1).opacity(0.86)]
                                : [Color.white.opacity(0.72), Color(hex: 0xFFF8F1).opacity(0.56)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(
                    color: DayCueTheme.glassShadow.opacity(hover.hovering && isEnabled ? 0.16 : 0),
                    radius: 8,
                    x: 0,
                    y: 3
                )
        }
    }

    @ViewBuilder
    private var rim: some View {
        if kind == .primary {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.50), Color.white.opacity(0.10)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.95),
                            (hover.hovering && isEnabled ? DayCueTheme.orange.opacity(0.45) : DayCueTheme.lineStrong.opacity(0.85))
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        }
    }
}

/// Vector brand mark matching design/06-app-icon.png: orange clock ring with brown
/// hands and an orange bookmark badge carrying a white checkmark.
public struct BrandMarkView: View {
    var size: CGFloat = 30
    var showsPlate: Bool = true

    public init(size: CGFloat = 30, showsPlate: Bool = true) {
        self.size = size
        self.showsPlate = showsPlate
    }

    public var body: some View {
        ZStack {
            if showsPlate {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xFFFBF5), Color(hex: 0xFFE9D2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                            .stroke(Color.white.opacity(0.85), lineWidth: max(1, size * 0.02))
                    )
                    .shadow(color: Color(hex: 0xD98A45).opacity(0.22), radius: size * 0.08, x: 0, y: size * 0.035)
            }

            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let center = CGPoint(x: w * 0.455, y: h * 0.56)
                let ringRadius = w * 0.30
                let ringRect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)

                // Clock ring
                context.stroke(
                    Path(ellipseIn: ringRect),
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xFFAC55), Color(hex: 0xFF7C28), Color(hex: 0xFF9A3F)]),
                        startPoint: CGPoint(x: ringRect.minX, y: ringRect.minY),
                        endPoint: CGPoint(x: ringRect.maxX, y: ringRect.maxY)
                    ),
                    style: StrokeStyle(lineWidth: w * 0.088, lineCap: .round)
                )

                // Hour ticks at 12, 3, 6, 9 o'clock
                for angle in stride(from: 0.0, to: 360.0, by: 90.0) {
                    let radians = (angle - 90) * .pi / 180
                    let tickCenter = CGPoint(
                        x: center.x + cos(radians) * ringRadius * 0.72,
                        y: center.y + sin(radians) * ringRadius * 0.72
                    )
                    let tickRect = CGRect(x: -w * 0.018, y: -w * 0.044, width: w * 0.036, height: w * 0.088)
                    var tickContext = context
                    tickContext.translateBy(x: tickCenter.x, y: tickCenter.y)
                    tickContext.rotate(by: Angle(radians: radians + .pi / 2))
                    tickContext.fill(Path(roundedRect: tickRect, cornerRadius: w * 0.018), with: .color(Color(hex: 0xF08A31)))
                }

                // Hands
                var hands = Path()
                hands.move(to: CGPoint(x: center.x - w * 0.13, y: center.y - w * 0.075))
                hands.addLine(to: center)
                hands.addLine(to: CGPoint(x: center.x + w * 0.145, y: center.y - w * 0.085))
                context.stroke(
                    hands,
                    with: .color(DayCueTheme.brown),
                    style: StrokeStyle(lineWidth: w * 0.072, lineCap: .round, lineJoin: .round)
                )

                // Center pin
                let pinR = w * 0.066
                context.fill(
                    Path(ellipseIn: CGRect(x: center.x - pinR, y: center.y - pinR, width: pinR * 2, height: pinR * 2)),
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xFFB157), Color(hex: 0xFF7A26)]),
                        startPoint: CGPoint(x: center.x, y: center.y - pinR),
                        endPoint: CGPoint(x: center.x, y: center.y + pinR)
                    )
                )

                // Bookmark badge with checkmark at top-right
                let badgeRect = CGRect(x: w * 0.59, y: h * 0.185, width: w * 0.255, height: h * 0.31)
                let badge = Path(roundedRect: badgeRect, cornerRadius: w * 0.06)
                context.fill(
                    badge,
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xFFA640), Color(hex: 0xFF7A22)]),
                        startPoint: CGPoint(x: badgeRect.minX, y: badgeRect.minY),
                        endPoint: CGPoint(x: badgeRect.maxX, y: badgeRect.maxY)
                    )
                )
                var check = Path()
                check.move(to: CGPoint(x: badgeRect.minX + badgeRect.width * 0.27, y: badgeRect.midY + badgeRect.height * 0.01))
                check.addLine(to: CGPoint(x: badgeRect.minX + badgeRect.width * 0.44, y: badgeRect.midY + badgeRect.height * 0.16))
                check.addLine(to: CGPoint(x: badgeRect.minX + badgeRect.width * 0.75, y: badgeRect.midY - badgeRect.height * 0.16))
                context.stroke(
                    check,
                    with: .color(.white),
                    style: StrokeStyle(lineWidth: w * 0.058, lineCap: .round, lineJoin: .round)
                )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

public struct StatusBadge: View {
    let status: TaskStatus

    public init(status: TaskStatus) {
        self.status = status
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.systemImage)
                .font(.system(size: 9, weight: .bold))
            Text(status.displayName)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(status.foregroundColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(status.backgroundColor))
        .lineLimit(1)
    }
}

public enum TimeDisplay {
    public static func clockText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

extension View {
    func dayCueCard(cornerRadius: CGFloat = 18) -> some View {
        self
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.66),
                                    Color(hex: 0xFFFBF6).opacity(0.40),
                                    Color(hex: 0xFFF3E6).opacity(0.22)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.46), Color.white.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                }
                .compositingGroup()
                .shadow(color: DayCueTheme.glassShadow.opacity(0.15), radius: 22, x: 0, y: 10)
                .shadow(color: DayCueTheme.glassShadow.opacity(0.06), radius: 4, x: 0, y: 1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                Color.white.opacity(0.32),
                                DayCueTheme.glassEdge.opacity(0.62)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
    }

    func dayCueRow(cornerRadius: CGFloat = 13, active: Bool = false, hovered: Bool = false, error: Bool = false) -> some View {
        let fillColors: [Color] = active
            ? [Color(hex: 0xFFF7EE).opacity(0.92), Color(hex: 0xFFE9D5).opacity(0.78)]
            : [
                Color.white.opacity(hovered ? 0.94 : 0.76),
                Color(hex: 0xFFF9F3).opacity(hovered ? 0.84 : 0.60)
            ]
        let strokeColors: [Color] = error
            ? [DayCueTheme.danger.opacity(0.55), DayCueTheme.danger.opacity(0.32)]
            : active
                ? [DayCueTheme.orange.opacity(0.55), DayCueTheme.orange.opacity(0.22)]
                : [
                    Color.white.opacity(hovered ? 0.98 : 0.80),
                    DayCueTheme.glassEdge.opacity(hovered ? 0.85 : 0.58)
                ]
        return self
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: fillColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(hovered ? 0.55 : 0.38), Color.white.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                }
                .shadow(
                    color: active
                        ? DayCueTheme.orange.opacity(0.16)
                        : DayCueTheme.glassShadow.opacity(hovered ? 0.14 : 0.07),
                    radius: hovered ? 10 : 5,
                    x: 0,
                    y: hovered ? 4 : 2
                )
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: strokeColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .animation(.easeOut(duration: 0.16), value: hovered)
    }
}


@MainActor
final class HoverModel: ObservableObject {
    @Published var hovering = false
}
