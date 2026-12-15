import SwiftUI

public struct SettingsSheet: View {
    @ObservedObject private var viewModel: AppViewModel
    @Environment(\.dismiss) private var dismiss

    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 14) {
                remindersSection
                loginSection
                notificationSection
                dataSection
            }
            footer
        }
        .padding(22)
        .frame(width: 500)
        .background {
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0xFDF8F2), DayCueTheme.cream, Color(hex: 0xFBEFE3)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                GeometryReader { geo in
                    Circle()
                        .fill(DayCueTheme.auroraPeach.opacity(0.55))
                        .frame(width: 300, height: 300)
                        .blur(radius: 70)
                        .position(x: geo.size.width * 0.92, y: geo.size.height * 0.06)
                    Circle()
                        .fill(DayCueTheme.auroraRose.opacity(0.38))
                        .frame(width: 260, height: 260)
                        .blur(radius: 76)
                        .position(x: geo.size.width * 0.08, y: geo.size.height * 0.90)
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            viewModel.refreshSystemState()
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("设置")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(DayCueTheme.ink)
                Text("提醒、启动与本地数据")
                    .font(.system(size: 12))
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            Spacer()
            SettingsCloseButton {
                dismiss()
            }
        }
        .padding(.bottom, 15)
    }

    private var remindersSection: some View {
        SettingsCard(title: "提醒", systemImage: "bell.badge") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("暂停所有提醒")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(DayCueTheme.ink)
                        Text("暂停后不会弹出开始、收尾与状态确认提醒；已保存的计划与历史记录不受影响。")
                            .font(.system(size: 11))
                            .foregroundStyle(DayCueTheme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Toggle("", isOn: Binding(
                        get: { viewModel.remindersPaused },
                        set: { viewModel.requestPausedChange($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(DayCueTheme.orange)
                    .accessibilityLabel("暂停所有提醒")
                }
                Divider()
                    .overlay(
                        LinearGradient(
                            colors: [Color.clear, DayCueTheme.glassEdge.opacity(0.8), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .padding(.vertical, 2)
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("提醒音效")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(DayCueTheme.ink)
                        Text("开始、收尾、结束确认与继续提示会播放轻柔的玻璃铃声；锁屏系统通知也会按此开关发声。铃声由本机实时合成。")
                            .font(.system(size: 11))
                            .foregroundStyle(DayCueTheme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        Button("试听") {
                            viewModel.previewSound()
                        }
                        .buttonStyle(DayCueSecondaryButtonStyle())
                        .disabled(!viewModel.soundEnabled)
                        .help(viewModel.soundEnabled ? "播放开始提醒的音效" : "开启提醒音效后可试听")
                        .accessibilityLabel("试听提醒音效")
                        Toggle("", isOn: Binding(
                            get: { viewModel.soundEnabled },
                            set: { viewModel.requestSoundEnabledChange($0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(DayCueTheme.orange)
                        .accessibilityLabel("提醒音效")
                    }
                }
                if let error = viewModel.settingsError {
                    Text(error)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DayCueTheme.danger)
                }
            }
        }
    }

    private var loginSection: some View {
        SettingsCard(title: "启动", systemImage: "power") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("登录时自动启动")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(DayCueTheme.ink)
                        Text("登录 Mac 后自动在后台运行 DayCue，由菜单栏接管提醒。")
                            .font(.system(size: 11))
                            .foregroundStyle(DayCueTheme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("当前状态：\(viewModel.loginItemStatusText)")
                            .font(.system(size: 11))
                            .foregroundStyle(DayCueTheme.inkSecondary)
                    }
                    Spacer(minLength: 8)
                    Toggle("", isOn: Binding(
                        get: { viewModel.loginItemOn },
                        set: { viewModel.requestLoginItemChange($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(DayCueTheme.orange)
                    .accessibilityLabel("登录时自动启动")
                }
                if let error = viewModel.loginItemError {
                    Text(error)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DayCueTheme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var notificationSection: some View {
        SettingsCard(title: "通知", systemImage: "app.badge") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("系统通知权限")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DayCueTheme.ink)
                    Spacer()
                    Text(viewModel.notificationStatusText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(viewModel.notificationDenied ? DayCueTheme.warning : DayCueTheme.inkSecondary)
                }
                Text("锁屏或离开时，收尾和任务结束会用系统通知提示。权限被拒绝不会阻止保存计划。")
                    .font(.system(size: 11))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if viewModel.notificationDenied {
                        Button("打开系统通知设置…") {
                            viewModel.openNotificationSettings()
                        }
                        .buttonStyle(DayCueSecondaryButtonStyle())
                    }
                    if viewModel.notificationCanRequest {
                        Button("请求通知权限") {
                            viewModel.requestNotificationPermission()
                        }
                        .buttonStyle(DayCueSecondaryButtonStyle())
                    }
                }
            }
        }
    }

    private var dataSection: some View {
        SettingsCard(title: "数据", systemImage: "internaldrive") {
            VStack(alignment: .leading, spacing: 8) {
                Text("数据目录")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DayCueTheme.ink)
                Text(viewModel.dataDirectoryPath.isEmpty ? "~/Library/Application Support/DayCue" : viewModel.dataDirectoryPath)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(DayCueTheme.surfaceMuted.opacity(0.8)))
                HStack(spacing: 10) {
                    Button("在访达中显示") {
                        viewModel.revealDataDirectory()
                    }
                    .buttonStyle(DayCueSecondaryButtonStyle())
                    Text("计划、状态与去重记录只保存在本机，应用不发起网络请求。")
                        .font(.system(size: 11))
                        .foregroundStyle(DayCueTheme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var footer: some View {
        HStack(alignment: .center) {
            Text("DayCue 日序 · 版本 \(appVersion) · 本地优先")
                .font(.system(size: 11))
                .foregroundStyle(DayCueTheme.inkSecondary)
            Spacer()
            Button("完成") {
                dismiss()
            }
            .buttonStyle(DayCuePrimaryButtonStyle())
            .keyboardShortcut(.defaultAction)
        }
        .padding(.top, 14)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }
}

private struct SettingsCloseButton: View {
    let action: () -> Void
    @StateObject private var hover = HoverModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(hover.hovering ? DayCueTheme.orangeDeep : DayCueTheme.inkSecondary)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: hover.hovering
                                    ? [Color.white.opacity(0.95), DayCueTheme.orangeSoft.opacity(0.85)]
                                    : [Color.white.opacity(0.62), DayCueTheme.surfaceMuted.opacity(0.76)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.95), hover.hovering ? DayCueTheme.orange.opacity(0.35) : DayCueTheme.glassEdge.opacity(0.6)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: DayCueTheme.glassShadow.opacity(hover.hovering ? 0.18 : 0.06), radius: hover.hovering ? 6 : 3, x: 0, y: hover.hovering ? 3 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hover.hovering = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hover.hovering)
        .keyboardShortcut(.cancelAction)
        .help("关闭设置")
        .accessibilityLabel("关闭设置")
    }
}

private struct SettingsCard<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DayCueTheme.orangeDeep)
                    .frame(width: 22, height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xFFF4E7), Color(hex: 0xFFE3C8)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.95), DayCueTheme.orange.opacity(0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.8
                            )
                    )
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .dayCueCard(cornerRadius: 15)
    }
}
