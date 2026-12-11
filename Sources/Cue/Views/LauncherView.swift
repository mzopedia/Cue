import AppKit
import CueCore
import SwiftUI

struct LauncherView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool

    var body: some View {
        GlassPanelChrome(cornerRadius: 18) {
            VStack(spacing: 0) {
                topSearchBar
                if !state.allTags.isEmpty || state.hasPinnedPrompts {
                    CueHairlineDivider()
                    tagFilterStrip
                }
                CueHairlineDivider()
                dualPaneBody
            }
        }
        .frame(width: 740, height: 460)
        .onAppear {
            focusSearchSoon()
        }
        .onChange(of: state.launcherPresentationID) { _, _ in
            focusSearchSoon()
        }
        .onChange(of: state.searchQuery) { _, _ in
            state.ensureValidSelection()
        }
        .onChange(of: state.selectedTag) { _, _ in
            state.ensureValidSelection()
        }
        .onChange(of: state.pinnedOnly) { _, _ in
            state.ensureValidSelection()
        }
        .onChange(of: state.isEditing) { _, editing in
            if !editing && !state.isFillingVariables {
                focusSearchSoon()
            }
        }
        .onChange(of: state.isFillingVariables) { _, filling in
            if !filling && !state.isEditing {
                focusSearchSoon()
            }
        }
    }

    private func focusSearchSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
            searchFocused = true
        }
    }

    // MARK: - Top Search Row

    private var topSearchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("搜索 Prompt 标题、正文、标签或出处…", text: $state.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 14.5, weight: .regular))
                .focused($searchFocused)
                .onSubmit {
                    if !state.isEditing && !state.isFillingVariables {
                        state.useSelectedPrompt(copyOnly: false)
                    }
                }

            if !state.searchQuery.isEmpty {
                Button {
                    state.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("清空搜索")
            }

            HStack(spacing: 4) {
                if let pending = state.curatedSyncStatus.pendingUpdate {
                    Button {
                        state.applyPendingCuratedUpdate()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(pending.shortPillTitle)
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Git 仓库有作者精选 Prompt 更新（\(pending.menuSummary)），点击直接拉取合并，无需更新应用")
                }

                if let ready = state.updateStatus.readyUpdate {
                    Button {
                        state.installReadyUpdate()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 11, weight: .semibold))
                            Text("重启更新 \(ready.tag)")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(
                            Capsule()
                                .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.18 : 0.11))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.accentColor.opacity(colorScheme == .dark ? 0.32 : 0.22), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("新版本 \(ready.tag) 已在后台校验并签名完成，点击一键原子替换重启")
                }

                Button {
                    state.startCreateNewPrompt()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                        )
                }
                .buttonStyle(.plain)
                .help("新建 Prompt (⌘N)")

                Button {
                    state.onOpenSettings?()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                        )
                }
                .buttonStyle(.plain)
                .help("设置 (⌘,)")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
    }

    // MARK: - Subtle Tag Strip

    private var tagFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                FilterPillButton(
                    label: "全部",
                    isSelected: state.selectedTag == nil && !state.pinnedOnly
                ) {
                    state.selectedTag = nil
                    state.pinnedOnly = false
                }

                if state.hasPinnedPrompts {
                    FilterPillButton(
                        label: "置顶",
                        systemImage: "pin.fill",
                        isSelected: state.pinnedOnly
                    ) {
                        state.pinnedOnly.toggle()
                        if state.pinnedOnly { state.selectedTag = nil }
                    }
                }

                ForEach(state.allTags, id: \.self) { tag in
                    FilterPillButton(
                        label: "#\(tag)",
                        isSelected: state.selectedTag == tag
                    ) {
                        if state.selectedTag == tag {
                            state.selectedTag = nil
                        } else {
                            state.selectedTag = tag
                            state.pinnedOnly = false
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
        }
        .frame(height: 36)
    }

    // MARK: - Dual Pane Body

    private var dualPaneBody: some View {
        HStack(spacing: 0) {
            leftListPane
                .frame(width: 268)

            CueHairlineDivider(axis: .vertical)

            rightDetailPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Left Prompt List

    private var leftListPane: some View {
        let items = state.filteredPrompts
        return Group {
            if items.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "text.quote")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text(state.searchQuery.isEmpty ? "还没有收藏的 Prompt" : "没有找到匹配的 Prompt")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Button("新建一条") {
                        state.startCreateNewPrompt()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                PromptListRow(
                                    item: item,
                                    shortcutIndex: index < 9 ? index + 1 : nil,
                                    isSelected: state.selectedPrompt?.id == item.id
                                )
                                .id(item.id)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) {
                                    state.selectedID = item.id
                                    state.usePrompt(item, copyOnly: false)
                                }
                                .onTapGesture {
                                    state.selectedID = item.id
                                    state.isEditing = false
                                    state.isCreatingNew = false
                                    state.isFillingVariables = false
                                }
                                .contextMenu {
                                    Button("粘贴 (↩)") { state.usePrompt(item, copyOnly: false) }
                                    Button("仅复制 (⌘C)") { state.usePrompt(item, copyOnly: true) }
                                    Divider()
                                    Button(item.isPinned ? "取消置顶" : "置顶") { state.togglePin(id: item.id) }
                                    Button("编辑 (⌘E)") {
                                        state.selectedID = item.id
                                        state.startEditSelected()
                                    }
                                    Divider()
                                    Button("删除", role: .destructive) { state.deletePrompt(id: item.id) }
                                }
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: state.selectedID) { _, newID in
                        if let id = newID {
                            withAnimation(.easeOut(duration: 0.12)) {
                                proxy.scrollTo(id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Right Detail / Variable Fill / Inline Editor

    @ViewBuilder
    private var rightDetailPane: some View {
        if state.isEditing {
            PromptInlineEditorView(
                state: state,
                editingItem: state.isCreatingNew ? nil : state.selectedPrompt
            )
            .id(state.isCreatingNew ? "create-new" : (state.selectedPrompt?.id.uuidString ?? "edit"))
        } else if let item = state.selectedPrompt {
            if state.isFillingVariables && item.hasVariables {
                VariableFillPane(state: state, item: item)
                    .id("varfill-\(item.id.uuidString)")
            } else {
                PromptPreviewPane(state: state, item: item)
            }
        } else {
            VStack(spacing: 8) {
                Text("随时按 \(state.settings.captureHotKey.display) 收存网页里的好 Prompt")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("或点击右上角 + 手动新建")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Filter Pill

private struct FilterPillButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    var systemImage: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 9.5, weight: .semibold))
                }
                Text(label)
                    .font(.system(size: 12, weight: isSelected ? .medium : .regular))
            }
            .foregroundStyle(isSelected ? Color.white : Color.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule()
                    .fill(
                        isSelected
                            ? Color.accentColor
                            : (colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Left Row

private struct PromptListRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: PromptItem
    let shortcutIndex: Int?
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if item.isPinned {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 5.5, height: 5.5)
                    }
                    Text(item.title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Text(subtitleText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if let idx = shortcutIndex {
                KeyCapBadge(text: "⌘\(idx)")
                    .opacity(isSelected ? 1.0 : 0.72)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(rowBackground)
        )
    }

    private var rowBackground: Color {
        guard isSelected else { return .clear }
        return Color.accentColor.opacity(colorScheme == .dark ? 0.22 : 0.12)
    }

    private var subtitleText: String {
        var parts: [String] = []
        if let firstTag = item.tags.first {
            parts.append("#\(firstTag)")
        }
        if let src = item.displaySource {
            parts.append(src)
        }
        if parts.isEmpty {
            return item.content.replacingOccurrences(of: "\n", with: " ")
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Right Preview Pane

private struct PromptPreviewPane: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    let item: PromptItem

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Text(item.title)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    HStack(spacing: 4) {
                        HeaderIconButton(
                            systemName: item.isPinned ? "pin.fill" : "pin",
                            tint: item.isPinned ? .accentColor : .secondary,
                            help: item.isPinned ? "取消置顶 (⌘P)" : "置顶 (⌘P)"
                        ) {
                            state.togglePin(id: item.id)
                        }

                        HeaderIconButton(systemName: "pencil", tint: .secondary, help: "编辑 (⌘E)") {
                            state.startEditSelected()
                        }

                        HeaderIconButton(systemName: "trash", tint: .secondary, help: "删除 (⌘⌫)") {
                            state.deletePrompt(id: item.id)
                        }
                    }
                }

                // Quiet metadata row: tags + clickable source
                if !item.tags.isEmpty || item.displaySource != nil {
                    HStack(spacing: 6) {
                        ForEach(item.tags, id: \.self) { tag in
                            Text("#\(tag)")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                                )
                        }

                        if let urlString = item.sourceURL, let url = URL(string: urlString) {
                            Button {
                                NSWorkspace.shared.open(url)
                            } label: {
                                HStack(spacing: 3) {
                                    Text(item.displaySource ?? urlString)
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9.5, weight: .medium))
                                }
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("在浏览器打开出处：\(urlString)")
                        } else if let src = item.displaySource {
                            Text(src)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.tertiary)
                        }

                        Spacer()
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 15)
            .padding(.bottom, 12)

            CueHairlineDivider()

            // Full Prompt Body
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PromptHighlightedText(content: item.content)

                    if item.hasVariables && state.settings.promptVariablesBeforePaste {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.accentColor)
                            Text("含 \(item.variables.count) 个变量（\(item.variables.joined(separator: "、"))），按 ↩ 填入后粘贴")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.12 : 0.08))
                        )
                    }
                }
                .padding(18)
            }

            CueHairlineDivider()

            // Quiet Footer Action Bar
            HStack(spacing: 8) {
                Text("↑↓ 切换 · ⌘E 编辑 · ⌘P 置顶")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)

                Spacer()

                Button {
                    state.usePrompt(item, copyOnly: true)
                } label: {
                    Text("复制 ⌘C")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)

                Button {
                    state.usePrompt(item, copyOnly: false)
                } label: {
                    Text(primaryActionLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.accentColor)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
        }
    }

    private var primaryActionLabel: String {
        if item.hasVariables && state.settings.promptVariablesBeforePaste {
            return "填空并粘贴 ↩"
        }
        return state.settings.autoPasteOnSelect && state.accessibilityGranted ? "粘贴 ↩" : "复制 ↩"
    }
}

private struct HeaderIconButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let systemName: String
    let tint: Color
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Inline Variable Fill Pane

private struct VariableFillPane: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    let item: PromptItem
    @FocusState private var focusedVariable: String?

    var body: some View {
        let vars = item.variables
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(Color.accentColor).frame(width: 6, height: 6)
                    Text("填入变量 · \(item.title)")
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                }
                Spacer()
                Button("返回 Esc") {
                    state.isFillingVariables = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .frame(height: 44)

            CueHairlineDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 10) {
                        ForEach(Array(vars.enumerated()), id: \.element) { idx, varName in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(varName)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                                TextField("输入 \(varName)…", text: binding(for: varName))
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.75))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(
                                                focusedVariable == varName
                                                    ? Color.accentColor.opacity(0.75)
                                                    : (colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.10)),
                                                lineWidth: 1
                                            )
                                    )
                                    .focused($focusedVariable, equals: varName)
                                    .onSubmit {
                                        if idx + 1 < vars.count {
                                            focusedVariable = vars[idx + 1]
                                        } else {
                                            state.submitVariableFill(copyOnly: false)
                                        }
                                    }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("实时预览")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.tertiary)
                        PromptHighlightedText(content: item.content, variableValues: state.variableValues)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(colorScheme == .dark ? Color.white.opacity(0.045) : Color.black.opacity(0.035))
                            )
                    }
                }
                .padding(18)
            }

            CueHairlineDivider()

            HStack {
                Text("留空则保留原 {{变量}} 占位符")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("仅复制") {
                    state.submitVariableFill(copyOnly: true)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                )

                Button("粘贴成品 ↩") {
                    state.submitVariableFill(copyOnly: false)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.accentColor)
                )
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                focusedVariable = vars.first
            }
        }
    }

    private func binding(for name: String) -> Binding<String> {
        Binding(
            get: { state.variableValues[name] ?? "" },
            set: { state.variableValues[name] = $0 }
        )
    }
}

// MARK: - Inline Create / Edit Pane

private struct PromptInlineEditorView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    let editingItem: PromptItem?
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(editingItem == nil ? "新建 Prompt" : "编辑 Prompt")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button("取消 Esc") {
                    state.isEditing = false
                    state.isCreatingNew = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .frame(height: 44)

            CueHairlineDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    TextField("标题（留空将自动从正文首行提取）", text: $state.editorTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(fieldBackground)
                        .overlay(fieldBorder)
                        .focused($titleFocused)

                    VStack(alignment: .leading, spacing: 4) {
                        ZStack(alignment: .topLeading) {
                            if state.editorContent.isEmpty {
                                Text("粘贴或输入 Prompt 正文…")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.tertiary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .allowsHitTesting(false)
                            }
                            TextEditor(text: $state.editorContent)
                                .scrollContentBackground(.hidden)
                                .font(.system(size: 13))
                                .lineSpacing(4)
                                .padding(6)
                        }
                        .frame(minHeight: 156)
                        .background(fieldBackground)
                        .overlay(fieldBorder)

                        Text("支持用 {{变量名}} 添加可填空占位符")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }

                    TextField("标签（空格或逗号分隔，如：写作 编程）", text: $state.editorTagsText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(fieldBackground)
                        .overlay(fieldBorder)

                    TextField("来源链接（可选）", text: $state.editorSourceURL)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(fieldBackground)
                        .overlay(fieldBorder)
                }
                .padding(16)
            }

            CueHairlineDivider()

            HStack {
                Text("⌘↩ 快速保存")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("保存 ⌘↩") {
                    commitSave()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(state.editorContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.accentColor.opacity(0.4) : Color.accentColor)
                )
                .disabled(state.editorContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                titleFocused = true
            }
        }
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(colorScheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.72))
    }

    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.09), lineWidth: 0.8)
    }

    private func commitSave() {
        let parsedTags = PromptItem.parseTagString(state.editorTagsText)
        if let existing = editingItem {
            state.updatePrompt(
                id: existing.id,
                title: state.editorTitle,
                content: state.editorContent,
                tags: parsedTags,
                sourceURL: state.editorSourceURL
            )
        } else {
            state.saveNewPrompt(
                title: state.editorTitle,
                content: state.editorContent,
                tags: parsedTags,
                sourceURL: state.editorSourceURL
            )
            state.onShowToast?("已收入 Cue")
        }
    }
}
