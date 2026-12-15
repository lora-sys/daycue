import DayCueDomain
import SwiftUI

public struct ContentView: View {
    @ObservedObject private var viewModel: AppViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            DayCueBackdrop()
                .ignoresSafeArea()

            HStack(spacing: 0) {
                SidebarView(viewModel: viewModel)
                mainContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.20), value: viewModel.tab)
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
                .id(AppViewModel.Tab.today)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(x: reduceMotion ? 0 : -10)),
                    removal: .opacity.combined(with: .offset(x: reduceMotion ? 0 : 8))
                ))
        case .history:
            HistoryView(viewModel: viewModel)
                .id(AppViewModel.Tab.history)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(x: reduceMotion ? 0 : 10)),
                    removal: .opacity.combined(with: .offset(x: reduceMotion ? 0 : -8))
                ))
        }
    }
}

private struct DayCueBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [DayCueTheme.canvasTop, DayCueTheme.cream, DayCueTheme.canvasBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(DayCueTheme.auroraPeach.opacity(0.58))
                        .frame(width: geo.size.width * 0.58, height: geo.size.width * 0.58)
                        .blur(radius: 96)
                        .position(x: geo.size.width * 0.92, y: geo.size.height * 0.10)
                    Circle()
                        .fill(DayCueTheme.auroraRose.opacity(0.40))
                        .frame(width: geo.size.width * 0.46, height: geo.size.width * 0.46)
                        .blur(radius: 104)
                        .position(x: geo.size.width * 0.12, y: geo.size.height * 0.86)
                    Circle()
                        .fill(DayCueTheme.auroraGold.opacity(0.42))
                        .frame(width: geo.size.width * 0.44, height: geo.size.width * 0.44)
                        .blur(radius: 96)
                        .position(x: geo.size.width * 0.58, y: geo.size.height * 0.62)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel
    @Namespace private var selectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectionKey: String {
        viewModel.isSettingsPresented ? "settings" : viewModel.tab.rawValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.top, 50)
                .padding(.horizontal, 18)

            VStack(spacing: 6) {
                SidebarNavButton(
                    title: "今日计划",
                    systemImage: "calendar",
                    selected: viewModel.tab == .today && !viewModel.isSettingsPresented,
                    selectionNamespace: selectionNamespace
                ) {
                    viewModel.tab = .today
                }
                SidebarNavButton(
                    title: "历史记录",
                    systemImage: "clock",
                    selected: viewModel.tab == .history && !viewModel.isSettingsPresented,
                    selectionNamespace: selectionNamespace
                ) {
                    viewModel.tab = .history
                    viewModel.refreshHistory()
                }
                SidebarNavButton(
                    title: "设置",
                    systemImage: "gearshape",
                    selected: viewModel.isSettingsPresented,
                    selectionNamespace: selectionNamespace
                ) {
                    viewModel.openSettings()
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 26)
            .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84), value: selectionKey)

            if viewModel.remindersPaused {
                StatusPill(
                    text: "提醒已暂停",
                    systemImage: "pause.circle.fill",
                    tint: DayCueTheme.orangeDeep,
                    background: DayCueTheme.orangeSoft
                )
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Spacer(minLength: 12)

            SidebarFooterArt()
                .frame(height: 136)
                .frame(maxWidth: .infinity)
                .clipped()
        }
        .frame(width: 190)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.52),
                        Color(hex: 0xFDF3EA).opacity(0.40),
                        Color(hex: 0xFFEBDD).opacity(0.34)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .overlay(alignment: .trailing) {
            LinearGradient(
                colors: [Color.white.opacity(0.85), DayCueTheme.glassEdge.opacity(0.50)],
                startPoint: .top,
                endPoint: .bottom
            )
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
    let selectionNamespace: Namespace.ID
    let action: () -> Void
    @StateObject private var hover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .background {
                ZStack {
                    if selected {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xFFF4E8).opacity(0.96), Color(hex: 0xFFE4CC).opacity(0.84)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.0)],
                                            startPoint: .top,
                                            endPoint: .center
                                        )
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.95), DayCueTheme.orange.opacity(0.24)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1
                                    )
                            )
                            .shadow(color: DayCueTheme.orange.opacity(0.22), radius: 8, x: 0, y: 3)
                            .matchedGeometryEffect(id: "sidebarSelection", in: selectionNamespace)
                    } else if hover.hovering {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.45))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.7), lineWidth: 1)
                            )
                    }
                }
            }
            .overlay(alignment: .leading) {
                if selected {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xFFA65C), DayCueTheme.orange],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 3, height: 18)
                        .padding(.leading, 5)
                        .shadow(color: DayCueTheme.orange.opacity(0.5), radius: 3, x: 0, y: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hover.hovering)
        .onHover { hover.hovering = $0 }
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
