import AppKit
import DayCueDomain
import DayCuePresentation
import SwiftUI

public struct TodayView: View {
    @ObservedObject private var viewModel: AppViewModel
    @FocusState private var focusedField: FocusTarget?

    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 12) {
            TodayHeroBanner(dateLabel: viewModel.todayDateLabel)
                .frame(height: 148)
            planCard
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            applyPendingFocus()
        }
        .onChange(of: viewModel.focusTarget) { _, _ in
            applyPendingFocus()
        }
    }

    private func applyPendingFocus() {
        guard let target = viewModel.focusTarget else { return }
        focusedField = target
        viewModel.consumeFocusTarget()
    }

    private var planCard: some View {
        VStack(spacing: 0) {
            cardHeader

            if hasBanners {
                banners
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }

            if viewModel.todayDrafts.isEmpty {
                emptyState
            } else {
                taskList
                saveBar
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .dayCueCard(cornerRadius: 22)
    }

    private var cardHeader: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xFFF4E6), Color(hex: 0xFFDFC2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.6), Color.white.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.95), DayCueTheme.orange.opacity(0.22)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: DayCueTheme.orange.opacity(0.18), radius: 6, x: 0, y: 2)
                Image(systemName: "calendar")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DayCueTheme.orangeDeep)
            }
            .frame(width: 36, height: 36)

            Text("今日计划")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(DayCueTheme.ink)

            Text(viewModel.todayDateLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(DayCueTheme.orangeDeep.opacity(0.92))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.78), Color(hex: 0xFFF2E5).opacity(0.62)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.95), DayCueTheme.orange.opacity(0.20)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
                .padding(.top, 2)
                .lineLimit(1)

            Spacer(minLength: 8)

            if !viewModel.todayDrafts.isEmpty {
                Text(viewModel.todayTaskCountLabel)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.46))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                    )
            }

            Button {
                viewModel.addTask()
            } label: {
                Label("添加任务", systemImage: "plus")
            }
            .buttonStyle(DayCuePrimaryButtonStyle())
            .disabled(viewModel.todayReadOnly)
            .help(viewModel.todayReadOnly ? "当前计划为只读，无法添加任务" : "添加一项任务")
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    private var hasBanners: Bool {
        viewModel.todayReadOnly || viewModel.todayWarning != nil || viewModel.notificationDenied || viewModel.todaySaveError != nil
    }

    @ViewBuilder
    private var banners: some View {
        VStack(alignment: .leading, spacing: 8) {
            if viewModel.todayReadOnly {
                BannerView(
                    style: .warning,
                    text: viewModel.todayWarning ?? "当前计划为只读，无法修改。"
                )
            } else if let warning = viewModel.todayWarning {
                BannerView(style: .info, text: warning)
            }
            if viewModel.notificationDenied {
                BannerView(
                    style: .warning,
                    text: "系统通知已关闭：开始提醒、收尾提示和状态确认仍会显示，但锁屏或离开时收不到系统通知。计划保存不受影响。",
                    actionTitle: "打开通知设置",
                    action: viewModel.openNotificationSettings
                )
            }
            if let error = viewModel.todaySaveError {
                BannerView(style: .danger, text: error)
            }
        }
    }

    private var taskList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(viewModel.todayDrafts.enumerated()), id: \.element.id) { index, draft in
                    TodayTaskRow(
                        viewModel: viewModel,
                        draft: draft,
                        isLast: index == viewModel.todayDrafts.count - 1,
                        focus: $focusedField
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .defaultScrollAnchor(.top)
        .scrollIndicators(.automatic)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            VStack(spacing: 13) {
                ZStack {
                    Circle()
                        .fill(DayCueTheme.orange.opacity(0.16))
                        .frame(width: 96, height: 96)
                        .blur(radius: 16)
                    BrandMarkView(size: 62)
                }
                Text(viewModel.todayReadOnly ? "这一天暂无计划" : "今天还没有安排")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(DayCueTheme.ink)
                Text(viewModel.todayReadOnly
                     ? "当前计划为只读，无法在这里添加任务。"
                     : "把今天要做的事排成时间块。保存后，DayCue 会在开始和收尾时提醒你，其余时间不打扰。")
                    .font(.system(size: 13))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 380)
                if !viewModel.todayReadOnly {
                    Button {
                        viewModel.addTask()
                    } label: {
                        Label("添加第一项任务", systemImage: "plus")
                    }
                    .buttonStyle(DayCuePrimaryButtonStyle())
                    .padding(.top, 4)
                }
            }
            .padding(.vertical, 34)
            .padding(.horizontal, 28)
            .frame(maxWidth: 520)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.62), Color(hex: 0xFFF8F1).opacity(0.38)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.4), Color.white.opacity(0)],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.9), DayCueTheme.glassEdge.opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
            )
            Spacer(minLength: 14)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var saveBar: some View {
        HStack(spacing: 12) {
            Group {
                if viewModel.savedBannerVisible {
                    Label("已保存", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(DayCueTheme.completed)
                        .font(.system(size: 12.5, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.55)))
                        .overlay(Capsule().strokeBorder(DayCueTheme.completed.opacity(0.26), lineWidth: 1))
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                } else if viewModel.isDirty {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(DayCueTheme.orange)
                            .frame(width: 6, height: 6)
                            .shadow(color: DayCueTheme.orange.opacity(0.6), radius: 3)
                        Text(viewModel.todayReadOnly ? "只读计划无法保存修改" : "有未保存的修改")
                            .font(.system(size: 12))
                            .foregroundStyle(DayCueTheme.inkSecondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(DayCueTheme.orange.opacity(0.10)))
                    .overlay(Capsule().strokeBorder(DayCueTheme.orange.opacity(0.18), lineWidth: 1))
                    .transition(.opacity)
                } else {
                    Text("修改后按 ⌘S 保存；保存后由 DayCue 在后台按时提醒")
                        .font(.system(size: 12))
                        .foregroundStyle(DayCueTheme.inkSecondary)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: viewModel.savedBannerVisible)
            .animation(.easeOut(duration: 0.2), value: viewModel.isDirty)

            Spacer(minLength: 8)

            Button {
                viewModel.saveToday()
            } label: {
                HStack(spacing: 8) {
                    Text("保存今日计划")
                    Text("⌘S")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                        .opacity(0.92)
                }
            }
            .buttonStyle(DayCuePrimaryButtonStyle())
            .disabled(!viewModel.isDirty || viewModel.todayReadOnly)
            .help(viewModel.todayReadOnly ? "当前计划为只读" : "保存今日计划（⌘S）")
            .accessibilityLabel("保存今日计划")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [Color.white.opacity(0.0), DayCueTheme.glassEdge.opacity(0.65), Color.white.opacity(0.0)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
            .padding(.horizontal, 20)
        }
    }
}

private struct TodayHeroBanner: View {
    let dateLabel: String

    var body: some View {
        ZStack(alignment: .trailing) {
            LinearGradient(
                colors: [Color(hex: 0xF7E0D2), Color(hex: 0xFBE7D9), Color(hex: 0xFDF4EA)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { geo in
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(Color.white.opacity(0.55))
                        .frame(width: 300, height: 300)
                        .blur(radius: 44)
                        .position(x: geo.size.width * 0.86, y: -12)
                    Circle()
                        .fill(DayCueTheme.auroraPeach.opacity(0.55))
                        .frame(width: 260, height: 260)
                        .blur(radius: 46)
                        .position(x: geo.size.width * 0.14, y: geo.size.height * 0.94)
                    BannerSkyline()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xEABFA9).opacity(0.52), Color(hex: 0xF3D5C4).opacity(0.16)],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .frame(width: geo.size.width * 0.62, height: geo.size.height * 0.70)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .offset(x: -geo.size.width * 0.26)
                }
            }
            .allowsHitTesting(false)

            if let image = CharacterLibrary.image(named: CharacterLibrary.Portrait.hero) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 158, height: 151)
                    .clipped()
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .black, location: 0.30),
                                .init(color: .black, location: 1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .accessibilityHidden(true)
            } else {
                BrandMarkView(size: 72, showsPlate: false)
                    .opacity(0.35)
                    .padding(.trailing, 46)
                    .accessibilityHidden(true)
            }

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.0)],
                        startPoint: .topLeading,
                        endPoint: .center
                    )
                )
                .allowsHitTesting(false)

            HStack {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 5) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(DayCueTheme.orange)
                        Text("今日 · \(dateLabel)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(DayCueTheme.orangeDeep.opacity(0.94))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.84), Color(hex: 0xFFF4E8).opacity(0.58)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.98), DayCueTheme.orange.opacity(0.24)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: DayCueTheme.orange.opacity(0.16), radius: 6, x: 0, y: 2)

                    Text(Self.greeting())
                        .font(.system(size: 29, weight: .bold))
                        .foregroundStyle(DayCueTheme.ink)
                        .shadow(color: Color.white.opacity(0.55), radius: 1, x: 0, y: 1)
                    Text("专注当下的一件事，今天也会比昨天更进一步。")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(DayCueTheme.ink.opacity(0.70))
                        .lineLimit(2)
                }
                .padding(.leading, 26)
                .padding(.trailing, 170)
                Spacer(minLength: 0)
            }
        }
        .frame(height: 148)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.95), Color.white.opacity(0.35), DayCueTheme.glassEdge.opacity(0.55)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: DayCueTheme.glassShadow.opacity(0.18), radius: 20, x: 0, y: 9)
        .shadow(color: DayCueTheme.glassShadow.opacity(0.06), radius: 4, x: 0, y: 1)
        .accessibilityElement(children: .combine)
    }

    private static func greeting(date: Date = Date()) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5..<11: return "早上好"
        case 11..<13: return "中午好"
        case 13..<18: return "下午好"
        default: return "晚上好"
        }
    }
}

private struct BannerSkyline: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: 0, y: h))

        // A row of abstract city blocks with an antenna tower, echoing the draft's skyline.
        let blocks: [(CGFloat, CGFloat, CGFloat)] = [
            (0.00, 0.34, 0.10), (0.10, 0.22, 0.12), (0.22, 0.42, 0.09), (0.31, 0.30, 0.14),
            (0.45, 0.16, 0.10), (0.55, 0.38, 0.12), (0.67, 0.26, 0.09), (0.76, 0.48, 0.13), (0.89, 0.30, 0.11)
        ]
        for (x, top, width) in blocks {
            let blockRect = CGRect(x: x * w, y: top * h, width: width * w, height: h - top * h)
            path.addRect(blockRect)
        }
        // Tower
        let towerX = w * 0.40
        path.addRect(CGRect(x: towerX, y: h * 0.06, width: w * 0.018, height: h * 0.94))
        path.move(to: CGPoint(x: towerX + w * 0.009, y: h * 0.06))
        path.addLine(to: CGPoint(x: towerX - w * 0.03, y: h * 0.20))
        path.addLine(to: CGPoint(x: towerX + w * 0.048, y: h * 0.20))
        path.closeSubpath()
        // Antenna dish
        path.addEllipse(in: CGRect(x: towerX + w * 0.045, y: h * 0.20, width: w * 0.06, height: h * 0.13))

        path.addLine(to: CGPoint(x: w, y: h))
        path.closeSubpath()
        return path
    }
}

private struct TodayTaskRow: View {
    static let timeFieldWidth: CGFloat = 70

    @ObservedObject var viewModel: AppViewModel
    let draft: TaskDraft
    let isLast: Bool
    var focus: FocusState<FocusTarget?>.Binding
    @StateObject private var hover = HoverModel()
    @StateObject private var deleteHover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rowFocused: Bool {
        focus.wrappedValue?.taskID == draft.id
    }

    private var errors: [String] {
        guard let row = viewModel.rowErrors[draft.id] else { return [] }
        return [TaskField.start, .end, .title].compactMap { row[$0] }
    }

    private var isDirty: Bool {
        viewModel.dirtyTaskIDs.contains(draft.id)
    }

    private var currentMinute: Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private var hasStarted: Bool {
        guard let start = TimeText.parse(draft.startText) else { return false }
        return start <= currentMinute
    }

    private var isActiveNow: Bool {
        guard let start = TimeText.parse(draft.startText),
              let end = TimeText.parse(draft.endText) else { return false }
        return currentMinute >= start && currentMinute < end
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            timelineRail
            rowCard
                .padding(.bottom, isLast ? 0 : 8)
        }
    }

    private var timelineRail: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: 2, height: 21)
            ZStack {
                if isActiveNow {
                    Circle()
                        .fill(DayCueTheme.orange.opacity(0.28))
                        .frame(width: 22, height: 22)
                        .blur(radius: 4)
                }
                Circle()
                    .fill(isActiveNow ? DayCueTheme.orange : DayCueTheme.surface)
                    .frame(width: 12, height: 12)
                Circle()
                    .stroke(hasStarted ? DayCueTheme.orange : DayCueTheme.lineStrong, lineWidth: 3)
                    .frame(width: 12, height: 12)
            }
            if isLast {
                Color.clear.frame(width: 2, height: 14)
            } else {
                Rectangle()
                    .fill(hasStarted ? DayCueTheme.orange.opacity(0.55) : DayCueTheme.line.opacity(0.95))
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 24)
    }

    private var rowCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(isDirty ? DayCueTheme.orange : Color.clear)
                    .frame(width: 6, height: 6)
                    .help("未保存的修改")

                fieldBox(error: viewModel.rowErrors[draft.id]?[.start] != nil, focused: focus.wrappedValue == FocusTarget(taskID: draft.id, field: .start)) {
                    TextField("09:00", text: Binding(
                        get: { viewModel.draft(for: draft.id)?.startText ?? "" },
                        set: { viewModel.updateDraftStart(id: draft.id, text: $0) }
                    ))
                    .focused(focus, equals: FocusTarget(taskID: draft.id, field: .start))
                    .multilineTextAlignment(.center)
                    .font(.system(size: 13.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(DayCueTheme.ink)
                    .accessibilityLabel("开始时间")
                    .onSubmit { viewModel.saveToday() }
                }
                .frame(width: Self.timeFieldWidth)
                .disabled(viewModel.todayReadOnly)

                Text("–")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DayCueTheme.inkSecondary)

                fieldBox(error: viewModel.rowErrors[draft.id]?[.end] != nil, focused: focus.wrappedValue == FocusTarget(taskID: draft.id, field: .end)) {
                    TextField("10:00", text: Binding(
                        get: { viewModel.draft(for: draft.id)?.endText ?? "" },
                        set: { viewModel.updateDraftEnd(id: draft.id, text: $0) }
                    ))
                    .focused(focus, equals: FocusTarget(taskID: draft.id, field: .end))
                    .multilineTextAlignment(.center)
                    .font(.system(size: 13.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(DayCueTheme.ink)
                    .accessibilityLabel("结束时间")
                    .onSubmit { viewModel.saveToday() }
                }
                .frame(width: Self.timeFieldWidth)
                .disabled(viewModel.todayReadOnly)

                fieldBox(error: viewModel.rowErrors[draft.id]?[.title] != nil, focused: focus.wrappedValue == FocusTarget(taskID: draft.id, field: .title)) {
                    TextField("任务名称", text: Binding(
                        get: { viewModel.draft(for: draft.id)?.title ?? "" },
                        set: { viewModel.updateDraftTitle(id: draft.id, text: $0) }
                    ))
                    .focused(focus, equals: FocusTarget(taskID: draft.id, field: .title))
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(DayCueTheme.ink)
                    .accessibilityLabel("任务名称")
                    .onSubmit { viewModel.saveToday() }
                }
                .frame(maxWidth: .infinity)
                .disabled(viewModel.todayReadOnly)

                Button {
                    viewModel.deleteTask(id: draft.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(
                            viewModel.todayReadOnly
                                ? DayCueTheme.inkSecondary.opacity(0.35)
                                : (deleteHover.hovering ? DayCueTheme.danger : DayCueTheme.inkSecondary)
                        )
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(deleteHover.hovering ? DayCueTheme.danger.opacity(0.10) : Color.clear)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.todayReadOnly)
                .onHover { deleteHover.hovering = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: deleteHover.hovering)
                .help("删除任务")
                .accessibilityLabel("删除任务 \(draft.title)")
            }

            if !errors.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(errors, id: \.self) { message in
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 10))
                            Text(message)
                                .font(.system(size: 12))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(DayCueTheme.danger)
                    }
                }
                .padding(.leading, 14)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .dayCueRow(
            cornerRadius: 13,
            active: isActiveNow || rowFocused,
            hovered: hover.hovering,
            error: !errors.isEmpty
        )
        .onHover { hover.hovering = $0 }
        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func fieldBox<Content: View>(error: Bool, focused: Bool, @ViewBuilder content: () -> Content) -> some View {
        content()
            .textFieldStyle(.plain)
            .padding(.horizontal, 7)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        error
                            ? Color(hex: 0xFDF3F1).opacity(0.92)
                            : focused
                                ? Color.white.opacity(0.94)
                                : DayCueTheme.surfaceMuted.opacity(0.55)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(
                        error
                            ? DayCueTheme.danger.opacity(0.58)
                            : focused
                                ? DayCueTheme.orange.opacity(0.62)
                                : DayCueTheme.line.opacity(0.72),
                        lineWidth: focused && !error ? 1.3 : 1
                    )
            )
            .shadow(
                color: focused && !error ? DayCueTheme.orange.opacity(0.16) : .clear,
                radius: 4,
                x: 0,
                y: 1
            )
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: focused)
    }
}
