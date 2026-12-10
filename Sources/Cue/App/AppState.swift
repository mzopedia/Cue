import AppKit
import Combine
import CueCore
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var prompts: [PromptItem] = []
    @Published var settings: CueSettings
    @Published var searchQuery: String = ""
    @Published var selectedTag: String? = nil
    @Published var pinnedOnly: Bool = false
    @Published var selectedID: UUID? = nil

    // Right pane interactive modes inside Spotlight Launcher
    @Published var isEditing: Bool = false
    @Published var isCreatingNew: Bool = false
    @Published var isFillingVariables: Bool = false
    @Published var variableValues: [String: String] = [:]

    // Inline editor drafts inside Spotlight Launcher
    @Published var editorTitle: String = ""
    @Published var editorContent: String = ""
    @Published var editorTagsText: String = ""
    @Published var editorSourceURL: String = ""

    // Quick capture session
    @Published var captureDraftTitle: String = ""
    @Published var captureDraftContent: String = ""
    @Published var captureDraftTags: [String] = []
    @Published var captureNewTagInput: String = ""
    @Published var captureSourceTitle: String? = nil
    @Published var captureSourceURL: String? = nil
    @Published var captureSourceApp: String? = nil
    @Published var captureOrigin: CaptureOrigin = .empty

    // Presentation counters to reliably reset & focus SwiftUI inputs when reusing panels
    @Published var launcherPresentationID: UUID = UUID()
    @Published var capturePresentationID: UUID = UUID()

    // Permission & status
    @Published var accessibilityGranted: Bool = AccessibilityHelper.isTrusted
    @Published var launchAtLogin: Bool = LaunchAtLoginHelper.isEnabled
    @Published var launcherHotKeyConflict: Bool = false
    @Published var captureHotKeyConflict: Bool = false
    @Published var updateStatus: UpdateStatus = .idle

    let storage: PromptStorage
    let updateService = UpdateService()
    private var cancellables = Set<AnyCancellable>()
    var onSettingsChanged: (() -> Void)?
    var onDeliverPrompt: ((String, Bool) -> Void)?
    var onDismissLauncher: (() -> Void)?
    var onDismissCapture: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onShowToast: ((String) -> Void)?

    init(storage: PromptStorage = PromptStorage()) {
        self.storage = storage
        self.settings = storage.loadSettings()
        self.prompts = (try? storage.loadPrompts()) ?? PromptItem.starterPrompts()
        self.selectedID = filteredPrompts.first?.id

        updateService.$status
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newStatus in
                self?.updateStatus = newStatus
            }
            .store(in: &cancellables)
    }

    func checkForUpdatesManually() {
        updateService.checkForUpdates(manual: true)
    }

    func installReadyUpdate() {
        if let errorMsg = updateService.installReadyUpdate() {
            onShowToast?(errorMsg)
        }
    }

    var allTags: [String] {
        PromptEngine.allTags(from: prompts)
    }

    var hasPinnedPrompts: Bool {
        prompts.contains(where: \.isPinned)
    }

    var filteredPrompts: [PromptItem] {
        PromptEngine.filter(
            prompts: prompts,
            query: searchQuery,
            selectedTag: selectedTag,
            pinnedOnly: pinnedOnly
        )
    }

    var selectedPrompt: PromptItem? {
        if let id = selectedID, let found = filteredPrompts.first(where: { $0.id == id }) {
            return found
        }
        return filteredPrompts.first
    }

    func ensureValidSelection() {
        let visible = filteredPrompts
        if let id = selectedID, visible.contains(where: { $0.id == id }) {
            return
        }
        selectedID = visible.first?.id
    }

    func resetTransientStates() {
        isEditing = false
        isCreatingNew = false
        isFillingVariables = false
        variableValues = [:]
    }

    func prepareLauncherOpen() {
        accessibilityGranted = AccessibilityHelper.isTrusted
        resetTransientStates()
        searchQuery = ""
        selectedTag = nil
        pinnedOnly = false
        selectedID = filteredPrompts.first?.id
        launcherPresentationID = UUID()
    }

    func prepareCapture(payload: CapturedPayload) {
        accessibilityGranted = AccessibilityHelper.isTrusted
        captureDraftContent = payload.text
        captureDraftTitle = payload.text.isEmpty ? "" : PromptEngine.inferTitle(from: payload.text, sourceTitle: payload.sourceTitle)
        captureDraftTags = []
        captureNewTagInput = ""
        captureSourceTitle = payload.sourceTitle
        captureSourceURL = payload.sourceURL
        captureSourceApp = payload.sourceApp
        captureOrigin = payload.origin
        capturePresentationID = UUID()
    }

    func moveSelection(delta: Int) {
        let visible = filteredPrompts
        guard !visible.isEmpty else { return }
        isFillingVariables = false
        if let currentID = selectedID, let idx = visible.firstIndex(where: { $0.id == currentID }) {
            let nextIdx = max(0, min(visible.count - 1, idx + delta))
            selectedID = visible[nextIdx].id
        } else {
            selectedID = visible.first?.id
        }
    }

    func triggerQuickPick(index: Int, copyOnly: Bool = false) {
        let visible = filteredPrompts
        guard index >= 0 && index < visible.count else { return }
        selectedID = visible[index].id
        usePrompt(visible[index], copyOnly: copyOnly)
    }

    func useSelectedPrompt(copyOnly: Bool = false) {
        guard let item = selectedPrompt else { return }
        usePrompt(item, copyOnly: copyOnly)
    }

    func usePrompt(_ item: PromptItem, copyOnly: Bool = false) {
        if !copyOnly && settings.promptVariablesBeforePaste && item.hasVariables {
            selectedID = item.id
            isEditing = false
            isCreatingNew = false
            var initial: [String: String] = [:]
            for v in item.variables {
                initial[v] = variableValues[v] ?? ""
            }
            variableValues = initial
            isFillingVariables = true
            return
        }

        recordUsage(for: item.id)
        let shouldAutoPaste = !copyOnly && settings.autoPasteOnSelect
        onDeliverPrompt?(item.content, shouldAutoPaste)
    }

    func submitVariableFill(copyOnly: Bool = false) {
        guard let item = selectedPrompt else { return }
        let rendered = PromptEngine.render(content: item.content, values: variableValues)
        isFillingVariables = false
        variableValues = [:]
        recordUsage(for: item.id)
        let shouldAutoPaste = !copyOnly && settings.autoPasteOnSelect
        onDeliverPrompt?(rendered, shouldAutoPaste)
    }

    func startCreateNewPrompt() {
        isFillingVariables = false
        isCreatingNew = true
        editorTitle = ""
        editorContent = ""
        editorTagsText = ""
        editorSourceURL = ""
        isEditing = true
    }

    func startEditSelected() {
        guard let item = selectedPrompt else { return }
        isFillingVariables = false
        isCreatingNew = false
        editorTitle = item.title
        editorContent = item.content
        editorTagsText = item.tags.joined(separator: " ")
        editorSourceURL = item.sourceURL ?? ""
        isEditing = true
    }

    func saveNewPrompt(
        title: String,
        content: String,
        tags: [String],
        sourceTitle: String? = nil,
        sourceURL: String? = nil,
        sourceApp: String? = nil
    ) {
        let cleanContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanContent.isEmpty else { return }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? PromptEngine.inferTitle(from: cleanContent, sourceTitle: sourceTitle) : cleanTitle

        let item = PromptItem(
            title: finalTitle,
            content: cleanContent,
            tags: tags,
            sourceTitle: sourceTitle,
            sourceURL: sourceURL,
            sourceApp: sourceApp
        )
        prompts.insert(item, at: 0)
        persistPrompts()
        selectedTag = nil
        pinnedOnly = false
        searchQuery = ""
        selectedID = item.id
        isEditing = false
        isCreatingNew = false
    }

    func updatePrompt(
        id: UUID,
        title: String,
        content: String,
        tags: [String],
        sourceURL: String?
    ) {
        guard let idx = prompts.firstIndex(where: { $0.id == id }) else { return }
        let cleanContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanContent.isEmpty else { return }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)

        prompts[idx].title = cleanTitle.isEmpty ? PromptEngine.inferTitle(from: cleanContent, sourceTitle: prompts[idx].sourceTitle) : cleanTitle
        prompts[idx].content = cleanContent
        prompts[idx].tags = PromptItem.normalizeTags(tags)
        prompts[idx].sourceURL = sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        prompts[idx].updatedAt = Date()
        persistPrompts()
        isEditing = false
        isCreatingNew = false
        onShowToast?("已保存修改")
    }

    func saveCaptureDraft() -> Bool {
        let cleanContent = captureDraftContent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanContent.isEmpty else { return false }
        saveNewPrompt(
            title: captureDraftTitle,
            content: cleanContent,
            tags: captureDraftTags,
            sourceTitle: captureSourceTitle,
            sourceURL: captureSourceURL,
            sourceApp: captureSourceApp
        )
        onDismissCapture?()
        onShowToast?("已收入 Cue")
        return true
    }

    func togglePin(id: UUID) {
        guard let idx = prompts.firstIndex(where: { $0.id == id }) else { return }
        prompts[idx].isPinned.toggle()
        prompts[idx].updatedAt = Date()
        persistPrompts()
        onShowToast?(prompts[idx].isPinned ? "已置顶" : "已取消置顶")
    }

    func deletePrompt(id: UUID) {
        let visibleBefore = filteredPrompts
        let idxBefore = visibleBefore.firstIndex(where: { $0.id == id })
        prompts.removeAll { $0.id == id }
        persistPrompts()
        isEditing = false
        isCreatingNew = false
        isFillingVariables = false

        let visibleAfter = filteredPrompts
        if let idx = idxBefore, !visibleAfter.isEmpty {
            selectedID = visibleAfter[min(idx, visibleAfter.count - 1)].id
        } else {
            selectedID = visibleAfter.first?.id
        }
        onShowToast?("已删除")
    }

    func saveSettings() {
        try? storage.saveSettings(settings)
        onSettingsChanged?()
    }

    func refreshAccessibility() {
        accessibilityGranted = AccessibilityHelper.isTrusted
    }

    func openDataFolder() {
        try? storage.ensureDirectoryExists()
        NSWorkspace.shared.activateFileViewerSelecting([storage.promptsURL])
    }

    func exportMarkdownToDesktop() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "cue-prompts.md"
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            let md = storage.exportMarkdown(prompts: prompts)
            try? md.write(to: url, atomically: true, encoding: .utf8)
            onShowToast?("已导出 Markdown")
        }
    }

    private func recordUsage(for id: UUID) {
        guard let idx = prompts.firstIndex(where: { $0.id == id }) else { return }
        prompts[idx].usageCount += 1
        prompts[idx].lastUsedAt = Date()
        persistPrompts()
    }

    private func persistPrompts() {
        try? storage.savePrompts(prompts)
    }
}
