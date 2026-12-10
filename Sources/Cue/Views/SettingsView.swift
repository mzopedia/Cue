import CueCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        Form {
            Section("全局快捷键") {
                HStack {
                    Picker("唤起 Cue 检索面板", selection: $state.settings.launcherHotKey) {
                        ForEach(HotKeyCombo.launcherPresets, id: \.self) { combo in
                            Text(combo.display).tag(combo)
                        }
                    }
                    if state.launcherHotKeyConflict {
                        Text("已被占用")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                HStack {
                    Picker("随手收存选中内容", selection: $state.settings.captureHotKey) {
                        ForEach(HotKeyCombo.capturePresets, id: \.self) { combo in
                            Text(combo.display).tag(combo)
                        }
                    }
                    if state.captureHotKeyConflict {
                        Text("已被占用")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }

            Section("交互行为") {
                Toggle("选择后自动粘贴回原应用（需辅助功能权限）", isOn: $state.settings.autoPasteOnSelect)
                Toggle("含 {{变量}} 时先弹出填空条再粘贴", isOn: $state.settings.promptVariablesBeforePaste)
                Toggle("收存时自动抓取当前浏览器网页链接与标题", isOn: $state.settings.captureBrowserSource)
                Toggle("登录 macOS 时自动启动 Cue", isOn: $state.launchAtLogin)
                    .onChange(of: state.launchAtLogin) { _, enabled in
                        if !LaunchAtLoginHelper.setEnabled(enabled) {
                            state.launchAtLogin = LaunchAtLoginHelper.isEnabled
                        }
                    }
            }

            Section("系统权限（自动抓选区 & 一键粘贴）") {
                HStack {
                    Image(systemName: state.accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(state.accessibilityGranted ? .green : .orange)
                    Text(state.accessibilityGranted ? "已获得辅助功能权限" : "尚未授予辅助功能权限（未授权时仍可复制手动粘贴）")
                        .font(.callout)
                    Spacer()
                    Button("刷新") {
                        state.refreshAccessibility()
                    }
                    .controlSize(.small)
                }

                if !state.accessibilityGranted {
                    HStack(spacing: 8) {
                        Button("请求授权") {
                            _ = AccessibilityHelper.requestPermissionPrompt()
                            state.refreshAccessibility()
                        }
                        Button("打开系统辅助功能设置") {
                            AccessibilityHelper.openAccessibilitySettings()
                        }
                    }
                }
            }

            Section("自动更新") {
                Toggle("静默检测并预备新版本（仅校验与签名通过后提示）", isOn: $state.settings.autoCheckUpdates)

                HStack(spacing: 8) {
                    updateStatusView
                    Spacer()
                    if let ready = state.updateStatus.readyUpdate {
                        Button("重启并更新 \(ready.tag)") {
                            state.installReadyUpdate()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else {
                        Button("立即检查") {
                            state.checkForUpdatesManually()
                        }
                        .controlSize(.small)
                        .disabled(isUpdateBusy)
                    }
                }

                HStack {
                    Text("当前版本：v\(state.updateService.currentVersion)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("查看 GitHub Releases ↗") {
                        if let url = URL(string: "https://github.com/\(UpdateEngine.defaultRepo)/releases") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }

            Section("本地数据") {
                LabeledContent("存储位置") {
                    Text(state.storage.promptsURL.path)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                HStack(spacing: 8) {
                    Button("在 Finder 中显示") {
                        state.openDataFolder()
                    }
                    Button("导出为 Markdown…") {
                        state.exportMarkdownToDesktop()
                    }
                    Spacer()
                    Text("共 \(state.prompts.count) 条 Prompt")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 520)
        .onChange(of: state.settings) { _, _ in
            state.saveSettings()
        }
        .onAppear {
            state.refreshAccessibility()
            state.launchAtLogin = LaunchAtLoginHelper.isEnabled
        }
    }

    private var isUpdateBusy: Bool {
        switch state.updateStatus {
        case .checking, .preparing:
            return true
        default:
            return false
        }
    }

    @ViewBuilder
    private var updateStatusView: some View {
        switch state.updateStatus {
        case .idle:
            Text("未检查")
                .font(.callout)
                .foregroundStyle(.secondary)
        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("正在探测最新版本…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        case .upToDate:
            Label("已是最新版本", systemImage: "checkmark.circle.fill")
                .font(.callout)
                .foregroundStyle(.green)
        case .preparing(let tag):
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("正在后台下载并验签 \(tag)…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        case .readyToInstall(let ready):
            VStack(alignment: .leading, spacing: 2) {
                Label("\(ready.tag) 已准备就绪", systemImage: "arrow.up.circle.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                Text(ready.signMode == "persistent"
                     ? "已校验 SHA-256 并沿用本机持久化签名（不会重置系统权限）"
                     : "已校验 SHA-256 与签名，点击后原子替换并重启")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .failed(let stage, let message):
            VStack(alignment: .leading, spacing: 2) {
                Label("更新未完成（\(stage)）", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}
