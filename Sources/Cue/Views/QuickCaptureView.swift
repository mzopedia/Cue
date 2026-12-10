import CueCore
import SwiftUI

struct QuickCaptureView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var titleFocused: Bool
    @FocusState private var contentFocused: Bool

    var body: some View {
        let detectedVars = PromptEngine.extractVariables(from: state.captureDraftContent)
        let suggestedTags = combinedTagChoices()

        GlassPanelChrome(cornerRadius: 18) {
            VStack(spacing: 0) {
                // Header
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 7, height: 7)
                    Text("收存到 Cue")
                        .font(.system(size: 13.5, weight: .semibold))

                    Text(state.captureOrigin.rawValue)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                        )

                    Spacer()

                    KeyCapBadge(text: state.settings.captureHotKey.display)
                }
                .padding(.horizontal, 16)
                .frame(height: 44)

                CueHairlineDivider()

                VStack(alignment: .leading, spacing: 11) {
                    // Auto-generated editable Title (Enter saves immediately!)
                    TextField("给这条 Prompt 起个好记的名字（留空自动生成）", text: $state.captureDraftTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(fieldBackground)
                        .overlay(fieldBorder)
                        .focused($titleFocused)
                        .onSubmit {
                            commitCapture()
                        }

                    // Editable Prompt Body
                    VStack(alignment: .leading, spacing: 4) {
                        ZStack(alignment: .topLeading) {
                            if state.captureDraftContent.isEmpty {
                                Text("粘贴或输入 Prompt 正文，支持 {{变量名}} 占位符…")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.tertiary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .allowsHitTesting(false)
                            }
                            TextEditor(text: $state.captureDraftContent)
                                .scrollContentBackground(.hidden)
                                .font(.system(size: 13))
                                .lineSpacing(4)
                                .padding(6)
                                .focused($contentFocused)
                        }
                        .frame(height: 126)
                        .background(fieldBackground)
                        .overlay(fieldBorder)

                        if !detectedVars.isEmpty {
                            Text("已识别变量：\(detectedVars.map { "{{\($0)}}" }.joined(separator: "  "))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(Color.accentColor)
                        }
                    }

                    // Tag quick chips + inline add tag
                    VStack(alignment: .leading, spacing: 6) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(suggestedTags, id: \.self) { tag in
                                    let selected = state.captureDraftTags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
                                    Button {
                                        toggleTag(tag)
                                    } label: {
                                        Text("#\(tag)")
                                            .font(.system(size: 11.5, weight: selected ? .medium : .regular))
                                            .foregroundStyle(selected ? Color.white : Color.secondary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3.5)
                                            .background(
                                                Capsule()
                                                    .fill(
                                                        selected
                                                            ? Color.accentColor
                                                            : (colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                                                    )
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }

                                TextField("+ 新标签", text: $state.captureNewTagInput)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 11.5))
                                    .frame(width: 72)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(
                                        Capsule()
                                            .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                                    )
                                    .onSubmit {
                                        addInlineTag()
                                    }
                            }
                        }

                        // Auto-captured source info
                        if let sourceLine = formattedSourceLine {
                            HStack(spacing: 6) {
                                Image(systemName: "link")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.tertiary)
                                Text(sourceLine)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    state.captureSourceURL = nil
                                    state.captureSourceTitle = nil
                                    state.captureSourceApp = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(.tertiary)
                                }
                                .buttonStyle(.plain)
                                .help("不保留来源信息")
                            }
                            .padding(.top, 2)
                        }
                    }
                }
                .padding(16)

                CueHairlineDivider()

                // Footer
                HStack {
                    Text("标题按 ↩ 或随时 ⌘↩ 秒存")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                    Spacer()

                    Button("取消") {
                        state.onDismissCapture?()
                    }
                    .keyboardShortcut(.escape, modifiers: [])
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)

                    Button("存入 ↩") {
                        commitCapture()
                    }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(canSave ? Color.accentColor : Color.accentColor.opacity(0.4))
                    )
                    .disabled(!canSave)
                }
                .padding(.horizontal, 16)
                .frame(height: 44)
            }
        }
        .frame(width: 448)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            focusInitialField()
        }
        .onChange(of: state.capturePresentationID) { _, _ in
            state.captureNewTagInput = ""
            focusInitialField()
        }
    }

    private var canSave: Bool {
        !state.captureDraftContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(colorScheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.75))
    }

    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.09), lineWidth: 0.8)
    }

    private var formattedSourceLine: String? {
        var parts: [String] = []
        if let app = state.captureSourceApp, !app.isEmpty {
            parts.append(app)
        }
        if let rawURL = state.captureSourceURL,
           let host = URL(string: rawURL)?.host {
            parts.append(host.hasPrefix("www.") ? String(host.dropFirst(4)) : host)
        } else if let title = state.captureSourceTitle, !title.isEmpty {
            parts.append(title)
        }
        return parts.isEmpty ? nil : "出处：" + parts.joined(separator: " · ")
    }

    private func combinedTagChoices() -> [String] {
        let base = state.allTags.isEmpty ? ["产品", "写作", "编程", "学习", "脑洞"] : state.allTags
        return PromptItem.normalizeTags(base + state.captureDraftTags)
    }

    private func toggleTag(_ tag: String) {
        if let idx = state.captureDraftTags.firstIndex(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            state.captureDraftTags.remove(at: idx)
        } else {
            state.captureDraftTags.append(tag)
        }
    }

    private func addInlineTag() {
        let parsed = PromptItem.parseTagString(state.captureNewTagInput)
        for t in parsed where !state.captureDraftTags.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
            state.captureDraftTags.append(t)
        }
        state.captureNewTagInput = ""
    }

    private func commitCapture() {
        if !state.captureNewTagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            addInlineTag()
        }
        _ = state.saveCaptureDraft()
    }

    private func focusInitialField() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            if state.captureDraftContent.isEmpty {
                contentFocused = true
            } else {
                titleFocused = true
            }
        }
    }
}
