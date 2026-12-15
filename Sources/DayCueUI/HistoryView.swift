import DayCueDomain
import SwiftUI

public struct HistoryView: View {
    @ObservedObject private var viewModel: AppViewModel
    @StateObject private var monthModel = HistoryMonthModel()

    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            HStack(alignment: .top, spacing: 14) {
                calendarCard
                    .frame(width: 212)
                detailCard
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .onAppear {
            viewModel.refreshHistory()
            syncMonthToSelection()
        }
        .onChange(of: viewModel.selectedHistoryDate) { _, _ in
            syncMonthToSelection()
        }
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("历史记录")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(DayCueTheme.ink)
                Text("回顾每一天的计划与执行，沉淀成长轨迹")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DayCueTheme.orange)
                Text(viewModel.historyItems.isEmpty ? "尚无记录" : "已保存 \(viewModel.historyItems.count) 天计划")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.78), Color(hex: 0xFFF3E7).opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95), DayCueTheme.orange.opacity(0.20)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: DayCueTheme.glassShadow.opacity(0.08), radius: 6, x: 0, y: 2)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Date navigation

    private func syncMonthToSelection() {
        if let key = viewModel.selectedHistoryDate, let date = HistoryDateMath.date(fromKey: key) {
            monthModel.anchor = HistoryDateMath.startOfMonth(date)
        }
    }

    private func select(_ key: String) {
        viewModel.selectHistoryDate(key)
        if let date = HistoryDateMath.date(fromKey: key) {
            monthModel.anchor = HistoryDateMath.startOfMonth(date)
        }
    }

    private func shiftMonth(by value: Int) {
        if let shifted = HistoryDateMath.calendar.date(byAdding: .month, value: value, to: monthModel.anchor) {
            monthModel.anchor = HistoryDateMath.startOfMonth(shifted)
        }
    }

    private func stepDay(_ days: Int) {
        guard let current = viewModel.selectedHistoryDate,
              let target = HistoryDateMath.addingDays(days, to: current) else { return }
        select(target)
    }

    private var recordedDates: Set<String> {
        Set(viewModel.historyItems.map(\.date))
    }

    private var quickJumps: [HistoryQuickJump] {
        var items: [HistoryQuickJump] = [
            HistoryQuickJump(
                id: "today",
                title: "今天",
                detail: HistoryDateMath.shortDate(viewModel.todayDateKey),
                dateKey: viewModel.todayDateKey,
                systemImage: "calendar"
            )
        ]
        let yesterday = HistoryDateMath.addingDays(-1, to: viewModel.todayDateKey)
        if let yesterday {
            items.append(
                HistoryQuickJump(
                    id: "yesterday",
                    title: "昨天",
                    detail: HistoryDateMath.shortDate(yesterday),
                    dateKey: yesterday,
                    systemImage: "calendar"
                )
            )
        }
        if let latest = viewModel.historyItems.first(where: { $0.date != viewModel.todayDateKey && $0.date != yesterday }) {
            items.append(
                HistoryQuickJump(
                    id: "latest-\(latest.date)",
                    title: "最近记录",
                    detail: HistoryDateMath.shortDate(latest.date),
                    dateKey: latest.date,
                    systemImage: "clock.arrow.circlepath"
                )
            )
        }
        return items
    }

    // MARK: - Calendar card

    private var calendarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                monthButton(systemImage: "chevron.left", label: "上个月") { shiftMonth(by: -1) }
                Spacer(minLength: 2)
                Text(HistoryDateMath.monthTitle(monthModel.anchor))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(DayCueTheme.ink)
                    .lineLimit(1)
                Spacer(minLength: 2)
                monthButton(systemImage: "chevron.right", label: "下个月") { shiftMonth(by: 1) }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 5) {
                ForEach(HistoryDateMath.weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(DayCueTheme.inkSecondary.opacity(0.85))
                        .frame(height: 16)
                }
                ForEach(Array(HistoryDateMath.monthGrid(for: monthModel.anchor).enumerated()), id: \.offset) { _, date in
                    if let date {
                        let key = HistoryDateMath.key(from: date)
                        HistoryDayCell(
                            day: HistoryDateMath.calendar.component(.day, from: date),
                            key: key,
                            selected: viewModel.selectedHistoryDate == key,
                            isToday: key == viewModel.todayDateKey,
                            hasRecord: recordedDates.contains(key),
                            isFuture: key > viewModel.todayDateKey
                        ) {
                            select(key)
                        }
                    } else {
                        Color.clear.frame(height: 34)
                    }
                }
            }

            Rectangle()
                .fill(DayCueTheme.line.opacity(0.85))
                .frame(height: 1)
                .padding(.top, 2)

            Text("快速跳转")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(DayCueTheme.inkSecondary)

            VStack(spacing: 5) {
                ForEach(quickJumps) { item in
                    quickJumpRow(item)
                }
            }
        }
        .padding(14)
        .dayCueCard(cornerRadius: 18)
    }

    private func monthButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        HistoryHoverIconButton(systemImage: systemImage, label: label, diameter: 26, disabled: false, action: action)
    }

    private func quickJumpRow(_ item: HistoryQuickJump) -> some View {
        HistoryQuickJumpButton(
            item: item,
            selected: viewModel.selectedHistoryDate == item.dateKey
        ) {
            select(item.dateKey)
        }
    }

    // MARK: - Detail card

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if viewModel.selectedHistoryDate != nil {
                detailHeader
                if let plan = viewModel.historyPlan {
                    summaryChips(for: plan)
                }
                detailBanners
                detailContent
            } else {
                emptyDetail
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dayCueCard(cornerRadius: 18)
    }

    private var detailHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xFFF4E7), Color(hex: 0xFFE3C9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.95), DayCueTheme.orange.opacity(0.20)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: DayCueTheme.orange.opacity(0.14), radius: 5, x: 0, y: 2)
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DayCueTheme.orangeDeep)
            }
            .frame(width: 32, height: 32)

            Text(viewModel.selectedHistoryLabel)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(DayCueTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            Spacer(minLength: 6)
            if viewModel.historyReadOnly {
                StatusPill(
                    text: "只读",
                    systemImage: "lock.fill",
                    tint: DayCueTheme.inkSecondary,
                    background: DayCueTheme.surfaceMuted
                )
            }
            dayStepButton(systemImage: "chevron.left", label: "前一天", disabled: false) { stepDay(-1) }
            dayStepButton(
                systemImage: "chevron.right",
                label: "后一天",
                disabled: (viewModel.selectedHistoryDate ?? "") >= viewModel.todayDateKey
            ) { stepDay(1) }
        }
    }

    private func dayStepButton(systemImage: String, label: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        HistoryHoverIconButton(systemImage: systemImage, label: label, diameter: 30, disabled: disabled, action: action)
    }

    private func summaryChips(for plan: DailyPlan) -> some View {
        let counts = Dictionary(grouping: plan.tasks, by: \.status).mapValues(\.count)
        return HStack(spacing: 6) {
            summaryChip("共 \(plan.tasks.count) 项", tint: DayCueTheme.inkSecondary, background: DayCueTheme.surfaceMuted)
            summaryChip("已完成 \(counts[.completed] ?? 0)", tint: DayCueTheme.completed, background: DayCueTheme.completedBackground)
            summaryChip("未完成 \(counts[.incomplete] ?? 0)", tint: DayCueTheme.incomplete, background: DayCueTheme.incompleteBackground)
            summaryChip("跳过 \(counts[.skipped] ?? 0)", tint: DayCueTheme.skipped, background: DayCueTheme.skippedBackground)
            summaryChip("未确认 \(counts[.pending] ?? 0)", tint: DayCueTheme.inkSecondary, background: DayCueTheme.surfaceMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summaryChip(_ text: String, tint: Color, background: Color) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(background.opacity(0.82)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8))
            .lineLimit(1)
            .fixedSize()
    }

    @ViewBuilder
    private var detailBanners: some View {
        if let warning = viewModel.historyWarning {
            BannerView(style: viewModel.historyReadOnly ? .warning : .info, text: warning)
        }
        if let error = viewModel.historyError {
            BannerView(style: .danger, text: error, actionTitle: "重试", action: viewModel.refreshHistory)
        }
    }

    private var currentMinute: Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private func isActiveNow(_ task: Task) -> Bool {
        guard viewModel.selectedHistoryDate == viewModel.todayDateKey,
              task.status == .pending else { return false }
        let now = currentMinute
        return now >= task.startMinute && now < task.endMinute
    }

    @ViewBuilder
    private var detailContent: some View {
        if let plan = viewModel.historyPlan {
            if plan.tasks.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(DayCueTheme.inkSecondary.opacity(0.7))
                    Text("这一天保存了空计划，没有任务。")
                        .font(.system(size: 13))
                        .foregroundStyle(DayCueTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(plan.tasks.enumerated()), id: \.element.id) { index, task in
                            HistoryTaskRow(
                                task: task,
                                isLast: index == plan.tasks.count - 1,
                                highlighted: isActiveNow(task),
                                readOnly: viewModel.historyReadOnly,
                                onSetStatus: { status in
                                    viewModel.updateHistoryStatus(taskID: task.id, status: status)
                                }
                            )
                        }
                    }
                    .padding(.top, 2)
                    .padding(.trailing, 4)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .defaultScrollAnchor(.top)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                footerNote
            }
        } else if viewModel.historyError == nil {
            VStack(spacing: 8) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(DayCueTheme.orange.opacity(0.7))
                Text("这一天没有找到计划记录。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(DayCueTheme.ink)
                Text("带橙色圆点的日期有已保存的计划，也可以回到「今日计划」安排今天。")
                    .font(.system(size: 12))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 300)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var footerNote: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "info.circle")
                .font(.system(size: 11))
            Text("时间经过或关闭提醒不会改变任务状态；只有点击一次状态按钮或在这里通过「⋯」手动修正，才会记为已确认。")
                .font(.system(size: 11))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(DayCueTheme.inkSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.38))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8)
        )
        .padding(.top, 6)
    }

    private var emptyDetail: some View {
        VStack(spacing: 13) {
            Spacer(minLength: 8)
            ZStack {
                Circle()
                    .stroke(DayCueTheme.orange.opacity(0.16), lineWidth: 1)
                    .frame(width: 96, height: 96)
                Circle()
                    .stroke(DayCueTheme.orange.opacity(0.26), lineWidth: 1)
                    .frame(width: 78, height: 78)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xFFF4E7), Color(hex: 0xFFDFC1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 58, height: 58)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                    .shadow(color: DayCueTheme.orange.opacity(0.22), radius: 10, x: 0, y: 4)
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(DayCueTheme.orangeDeep)
            }
            Text("还没有可查看的记录")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(DayCueTheme.ink)
            Text("在「今日计划」保存计划后，每一天的计划与执行状态都会自动保存在本机，可随时按日期回看。")
                .font(.system(size: 13))
                .foregroundStyle(DayCueTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 320)
            Button("去安排今天") {
                viewModel.tab = .today
            }
            .buttonStyle(DayCueSecondaryButtonStyle())
            .padding(.top, 2)
            Spacer(minLength: 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct HistoryQuickJump: Identifiable {
    let id: String
    let title: String
    let detail: String
    let dateKey: String
    let systemImage: String
}

private struct HistoryHoverIconButton: View {
    let systemImage: String
    let label: String
    let diameter: CGFloat
    let disabled: Bool
    let action: () -> Void
    @StateObject private var hover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var active: Bool { hover.hovering && !disabled }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(disabled ? DayCueTheme.inkSecondary.opacity(0.35) : (active ? DayCueTheme.orangeDeep : DayCueTheme.inkSecondary))
                .frame(width: diameter, height: diameter)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: active
                                    ? [Color.white.opacity(0.95), DayCueTheme.orangeSoft.opacity(0.85)]
                                    : [Color.white.opacity(0.62), DayCueTheme.surfaceMuted.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.95),
                                    active ? DayCueTheme.orange.opacity(0.38) : DayCueTheme.glassEdge.opacity(0.65)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(
                    color: active ? DayCueTheme.glassShadow.opacity(0.18) : DayCueTheme.glassShadow.opacity(0.06),
                    radius: active ? 6 : 3,
                    x: 0,
                    y: active ? 3 : 1
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .onHover { hover.hovering = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: active)
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct HistoryQuickJumpButton: View {
    let item: HistoryQuickJump
    let selected: Bool
    let action: () -> Void
    @StateObject private var hover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(selected ? DayCueTheme.orangeDeep : DayCueTheme.inkSecondary)
                    .frame(width: 14)
                Text(item.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DayCueTheme.ink)
                Spacer(minLength: 4)
                Text(item.detail)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            .padding(.horizontal, 9)
            .frame(height: 31)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: selected
                                ? [Color(hex: 0xFFF4E8).opacity(0.94), Color(hex: 0xFFE5CE).opacity(0.78)]
                                : [
                                    Color.white.opacity(hover.hovering ? 0.82 : 0.48),
                                    Color(hex: 0xFFF8F1).opacity(hover.hovering ? 0.70 : 0.34)
                                ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                selected
                                    ? DayCueTheme.orange.opacity(0.28)
                                    : DayCueTheme.glassEdge.opacity(hover.hovering ? 0.75 : 0.52)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: DayCueTheme.glassShadow.opacity(hover.hovering || selected ? 0.10 : 0.03), radius: hover.hovering ? 6 : 3, x: 0, y: 2)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover.hovering = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hover.hovering)
        .accessibilityLabel("跳转到\(item.title) \(item.detail)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

private struct HistoryDayCell: View {
    let day: Int
    let key: String
    let selected: Bool
    let isToday: Bool
    let hasRecord: Bool
    let isFuture: Bool
    let action: () -> Void
    @StateObject private var hover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text("\(day)")
                    .font(.system(size: 12.5, weight: selected ? .bold : (isToday ? .bold : .medium)))
                    .monospacedDigit()
                    .foregroundStyle(numberColor)
                    .frame(width: 28, height: 28)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(DayCueTheme.orangeGradient)
                                .shadow(color: DayCueTheme.orange.opacity(0.38), radius: 5, x: 0, y: 2)
                        } else if hover.hovering && !isFuture {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.white.opacity(0.72))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.95), lineWidth: 1)
                                )
                        }
                    }
                    .overlay {
                        if isToday && !selected {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(DayCueTheme.orange.opacity(0.55), lineWidth: 1.2)
                        }
                    }
                Circle()
                    .fill(hasRecord && !selected ? DayCueTheme.orange : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.hovering = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hover.hovering)
        .accessibilityLabel("\(HistoryDateMath.accessibleLabel(key))\(hasRecord ? "，有记录" : "")")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var numberColor: Color {
        if selected { return .white }
        if isFuture { return DayCueTheme.inkSecondary.opacity(0.45) }
        if isToday { return DayCueTheme.orangeDeep }
        return DayCueTheme.ink
    }
}

private struct HistoryTaskRow: View {
    let task: Task
    let isLast: Bool
    let highlighted: Bool
    let readOnly: Bool
    let onSetStatus: (TaskStatus) -> Void
    @StateObject private var hover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var railColor: Color {
        if task.status != .pending || highlighted { return DayCueTheme.orange }
        return DayCueTheme.lineStrong
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color.clear)
                    .frame(width: 2, height: 18)
                ZStack {
                    if highlighted {
                        Circle()
                            .fill(DayCueTheme.orange.opacity(0.28))
                            .frame(width: 21, height: 21)
                            .blur(radius: 4)
                    }
                    Circle()
                        .fill(highlighted ? DayCueTheme.orange : DayCueTheme.surface)
                        .frame(width: 11, height: 11)
                    Circle()
                        .stroke(railColor, lineWidth: 3)
                        .frame(width: 11, height: 11)
                }
                if isLast {
                    Color.clear.frame(width: 2, height: 12)
                } else {
                    Rectangle()
                        .fill(task.status != .pending ? DayCueTheme.orange.opacity(0.55) : DayCueTheme.line.opacity(0.95))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 22)

            rowCard
                .padding(.bottom, isLast ? 0 : 8)
        }
    }

    private var rowCard: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(task.timeRangeText)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(DayCueTheme.ink)
                .lineLimit(1)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.white.opacity(0.52))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(DayCueTheme.glassEdge.opacity(0.45), lineWidth: 0.8)
                )
                .frame(width: 98, alignment: .leading)

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DayCueTheme.ink)
                    .lineLimit(1)
                if let confirmedAt = task.confirmedAt {
                    Text("\(TimeDisplay.clockText(confirmedAt)) 确认")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(DayCueTheme.inkSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            StatusBadge(status: task.status)

            Menu {
                ForEach(TaskStatus.allCases, id: \.self) { status in
                    Button {
                        onSetStatus(status)
                    } label: {
                        if status == task.status {
                            Label("当前：\(status.displayName)", systemImage: "checkmark")
                        } else {
                            Text("修正为\(status.displayName)")
                        }
                    }
                    .disabled(status == task.status)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(readOnly ? DayCueTheme.inkSecondary.opacity(0.4) : (hover.hovering ? DayCueTheme.orangeDeep : DayCueTheme.inkSecondary))
                    .frame(width: 26, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(hover.hovering ? Color.white.opacity(0.55) : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(readOnly)
            .help("修正状态")
            .accessibilityLabel("修正「\(task.title)」的状态")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .dayCueRow(cornerRadius: 12, active: highlighted, hovered: hover.hovering)
        .onHover { hover.hovering = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hover.hovering)
    }
}

private enum HistoryDateMath {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.locale = Locale(identifier: "zh_CN")
        calendar.firstWeekday = 2
        return calendar
    }

    static let weekdaySymbols = ["一", "二", "三", "四", "五", "六", "日"]

    static func date(fromKey key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var components = DateComponents()
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        components.hour = 12
        return calendar.date(from: components)
    }

    static func key(from date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func addingDays(_ days: Int, to key: String) -> String? {
        guard let date = date(fromKey: key),
              let shifted = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return self.key(from: shifted)
    }

    static func startOfMonth(_ date: Date) -> Date {
        let parts = calendar.dateComponents([.year, .month], from: date)
        var components = DateComponents()
        components.year = parts.year
        components.month = parts.month
        components.day = 1
        components.hour = 12
        return calendar.date(from: components) ?? date
    }

    static func monthTitle(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return "\(parts.year ?? 0)年\(parts.month ?? 0)月"
    }

    static func shortDate(_ key: String) -> String {
        guard let date = date(fromKey: key) else { return key }
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)月\(parts.day ?? 0)日"
    }

    static func accessibleLabel(_ key: String) -> String {
        guard let date = date(fromKey: key) else { return key }
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)月\(parts.day ?? 0)日"
    }

    static func monthGrid(for anchor: Date) -> [Date?] {
        let first = startOfMonth(anchor)
        let firstWeekday = calendar.component(.weekday, from: first)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        let dayRange = calendar.range(of: .day, in: .month, for: first) ?? 1..<1
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for day in dayRange {
            var components = calendar.dateComponents([.year, .month], from: first)
            components.day = day
            components.hour = 12
            cells.append(calendar.date(from: components))
        }
        return cells
    }
}

private extension DayCueTheme {
    static let orangeGradient = LinearGradient(
        colors: [Color(hex: 0xFF9B4F), Color(hex: 0xF87A2A)],
        startPoint: .top,
        endPoint: .bottom
    )
}

@MainActor
private final class HistoryMonthModel: ObservableObject {
    @Published var anchor: Date = HistoryDateMath.startOfMonth(Date())
}
