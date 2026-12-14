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
        .padding(24)
        .frame(width: 500)
        .background(DayCueTheme.cream)
        .onAppear {
            viewModel.refreshSystemState()
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("设置")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(DayCueTheme.ink)
                Text("提醒、启动与本地数据")
                    .font(.system(size: 12))
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DayCueTheme.inkSecondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(DayCueTheme.surfaceMuted))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help("关闭设置")
            .accessibilityLabel("关闭设置")
        }
        .padding(.bottom, 16)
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
        .padding(.top, 16)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }
}

private struct SettingsCard<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DayCueTheme.orange)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DayCueTheme.inkSecondary)
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(DayCueTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(DayCueTheme.line, lineWidth: 1))
    }
}
