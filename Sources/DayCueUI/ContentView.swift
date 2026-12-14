import DayCueDomain
import SwiftUI

public struct ContentView: View {
    @ObservedObject private var viewModel: AppViewModel

    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [DayCueTheme.canvasTop, DayCueTheme.cream, DayCueTheme.canvasBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            HStack(spacing: 0) {
                SidebarView(viewModel: viewModel)
                mainContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 900, minHeight: 620)
        .sheet(isPresented: $viewModel.isSettingsPresented) {
            SettingsSheet(viewModel: viewModel)
        }
        .alert(
            "已经进入新的一天",
            isPresented: $viewModel.rolloverAlertPresented,
            presenting: viewModel.rolloverPrompt
        ) { _ in
            Button("保存到原日期") { viewModel.resolveRolloverSave() }
            Button("丢弃草稿", role: .destructive) { viewModel.resolveRolloverDiscard() }
            Button("稍后处理", role: .cancel) { viewModel.deferRollover() }
        } message: { prompt in
            Text(viewModel.rolloverMessage(for: prompt))
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        switch viewModel.tab {
        case .today:
            TodayView(viewModel: viewModel)
                .transition(.opacity)
        case .history:
            HistoryView(viewModel: viewModel)
                .transition(.opacity)
        }
    }
}

private struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.top, 50)
                .padding(.horizontal, 18)

            VStack(spacing: 6) {
                SidebarNavButton(
                    title: "今日计划",
                    systemImage: "calendar",
                    selected: viewModel.tab == .today
                ) {
                    viewModel.tab = .today
                }
                SidebarNavButton(
                    title: "历史记录",
                    systemImage: "clock",
                    selected: viewModel.tab == .history
                ) {
                    viewModel.tab = .history
                    viewModel.refreshHistory()
                }
                SidebarNavButton(
                    title: "设置",
                    systemImage: "gearshape",
                    selected: viewModel.isSettingsPresented
                ) {
                    viewModel.openSettings()
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 26)

            if viewModel.remindersPaused {
                StatusPill(
                    text: "提醒已暂停",
                    systemImage: "pause.circle.fill",
                    tint: DayCueTheme.orangeDeep,
                    background: DayCueTheme.orangeSoft
                )
                .padding(.horizontal, 18)
                .padding(.top, 14)
            }

            Spacer(minLength: 12)

            SidebarFooterArt()
                .frame(height: 136)
                .frame(maxWidth: .infinity)
                .clipped()
        }
        .frame(width: 190)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFDF8F2), Color(hex: 0xFBF1E7)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(DayCueTheme.line.opacity(0.85))
                .frame(width: 1)
        }
    }

    private var brand: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                BrandMarkView(size: 42)
                Text("DayCue")
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(DayCueTheme.ink)
            }
            Text("每日规划 · 专注执行 · 复盘沉淀")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(DayCueTheme.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }
}

private struct SidebarNavButton: View {
    let title: String
    let systemImage: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? DayCueTheme.orange : DayCueTheme.inkSecondary)
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 14, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? DayCueTheme.orangeDeep : DayCueTheme.ink.opacity(0.86))
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .frame(height: 42)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? DayCueTheme.orangeSoft : Color.clear)
            )
            .overlay(alignment: .leading) {
                if selected {
                    Capsule()
                        .fill(DayCueTheme.orange)
                        .frame(width: 3, height: 18)
                        .padding(.leading, 5)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

private struct SidebarFooterArt: View {
    var body: some View {
        ZStack {
            Canvas { context, size in
                let w = size.width
                let h = size.height

                func hillPath(base: CGFloat, amplitude: CGFloat, phase: CGFloat) -> Path {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: h))
                    path.addLine(to: CGPoint(x: 0, y: base))
                    let steps = 24
                    for step in 1...steps {
                        let x = CGFloat(step) / CGFloat(steps) * w
                        let y = base + amplitude * sin((x / w) * .pi * 1.6 + phase)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.closeSubpath()
                    return path
                }

                context.fill(
                    hillPath(base: h * 0.62, amplitude: h * 0.06, phase: 0.4),
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xFFE3C8, alpha: 0.85), Color(hex: 0xFFD8B4, alpha: 0.55)]),
                        startPoint: CGPoint(x: 0, y: h * 0.5),
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                context.fill(
                    hillPath(base: h * 0.78, amplitude: h * 0.055, phase: 2.2),
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0xFFD3A6, alpha: 0.95), Color(hex: 0xFFBE80, alpha: 0.9)]),
                        startPoint: CGPoint(x: 0, y: h * 0.7),
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                context.fill(
                    hillPath(base: h * 0.92, amplitude: h * 0.035, phase: 1.1),
                    with: .color(Color(hex: 0xFFB26C, alpha: 0.92))
                )
            }

            BrandMarkView(size: 46, showsPlate: false)
                .opacity(0.92)
                .offset(x: -22, y: -8)
        }
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFBF1E7, alpha: 0), Color(hex: 0xFDF6EE, alpha: 0.7)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .accessibilityHidden(true)
    }
}

struct StatusPill: View {
    let text: String
    let systemImage: String
    let tint: Color
    let background: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(background))
        .accessibilityElement(children: .combine)
    }
}
