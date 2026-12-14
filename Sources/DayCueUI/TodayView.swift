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
            TodayHeroBanner()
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
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(DayCueTheme.orangeSoft)
                Image(systemName: "calendar")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DayCueTheme.orangeDeep)
            }
            .frame(width: 36, height: 36)

            Text("今日计划")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(DayCueTheme.ink)

            Text(viewModel.todayDateLabel)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(DayCueTheme.inkSecondary)
                .padding(.top, 3)
                .lineLimit(1)

            Spacer(minLength: 8)

            if !viewModel.todayDrafts.isEmpty {
                Text(viewModel.todayTaskCountLabel)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(DayCueTheme.surfaceMuted))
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
                BrandMarkView(size: 62)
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
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: 0xFFF9F3).opacity(0.9))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(DayCueTheme.lineStrong.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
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
                        .font(.system(size: 13, weight: .semibold))
                } else if viewModel.isDirty {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(DayCueTheme.orange)
                            .frame(width: 6, height: 6)
                        Text(viewModel.todayReadOnly ? "只读计划无法保存修改" : "有未保存的修改")
                            .font(.system(size: 12))
                            .foregroundStyle(DayCueTheme.inkSecondary)
                    }
                } else {
                    Text("修改后按 ⌘S 保存；保存后由 DayCue 在后台按时提醒")
                        .font(.system(size: 12))
                        .foregroundStyle(DayCueTheme.inkSecondary)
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
                        .opacity(0.78)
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
            Rectangle()
                .fill(DayCueTheme.line.opacity(0.8))
                .frame(height: 1)
                .padding(.horizontal, 20)
        }
    }
}

private struct TodayHeroBanner: View {
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [Color(hex: 0xF7E2D5), Color(hex: 0xFBE9DD), Color(hex: 0xFDF4EA)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                BannerSkyline()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xEABFA9).opacity(0.62), Color(hex: 0xF3D5C4).opacity(0.30)],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: geo.size.width * 0.62, height: geo.size.height * 0.66)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .offset(x: -geo.size.width * 0.26)

                if let image = CharacterLibrary.image(named: CharacterLibrary.Portrait.hero) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.height * 1.06, height: geo.size.height * 1.02)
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
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .accessibilityHidden(true)
                } else {
                    BrandMarkView(size: 72, showsPlate: false)
                        .opacity(0.35)
                        .padding(.trailing, 46)
                        .frame(maxHeight: .infinity)
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text(Self.greeting())
                        .font(.system(size: 29, weight: .bold))
                        .foregroundStyle(DayCueTheme.ink)
                    Text("专注当下的一件事，今天也会比昨天更进一步。")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(DayCueTheme.ink.opacity(0.68))
                        .lineLimit(2)
                }
                .padding(.leading, 26)
                .padding(.trailing, geo.size.height * 1.0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.65), lineWidth: 1)
        )
        .shadow(color: Color(hex: 0xC98A4A).opacity(0.10), radius: 16, x: 0, y: 7)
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

                fieldBox(error: viewModel.rowErrors[draft.id]?[.start] != nil) {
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

                fieldBox(error: viewModel.rowErrors[draft.id]?[.end] != nil) {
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

                fieldBox(error: viewModel.rowErrors[draft.id]?[.title] != nil) {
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
                        .foregroundStyle(viewModel.todayReadOnly ? DayCueTheme.inkSecondary.opacity(0.35) : DayCueTheme.inkSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.todayReadOnly)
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
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(isActiveNow ? DayCueTheme.orangeTint : DayCueTheme.surfaceRow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(
                    errors.isEmpty
                        ? (isActiveNow ? DayCueTheme.orange.opacity(0.30) : DayCueTheme.line)
                        : DayCueTheme.danger.opacity(0.45),
                    lineWidth: 1
                )
        )
        .shadow(color: Color(hex: 0xC98A4A).opacity(0.06), radius: 5, x: 0, y: 2)
    }

    private func fieldBox<Content: View>(error: Bool, @ViewBuilder content: () -> Content) -> some View {
        content()
            .textFieldStyle(.plain)
            .padding(.horizontal, 7)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(error ? Color(hex: 0xFDF3F1) : DayCueTheme.surfaceMuted.opacity(0.60))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(error ? DayCueTheme.danger.opacity(0.55) : DayCueTheme.line.opacity(0.9), lineWidth: 1)
            )
    }
}
