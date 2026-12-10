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
        .frame(width: 490, height: 420)
        .onChange(of: state.settings) { _, _ in
            state.saveSettings()
        }
        .onAppear {
            state.refreshAccessibility()
            state.launchAtLogin = LaunchAtLoginHelper.isEnabled
        }
    }
}
