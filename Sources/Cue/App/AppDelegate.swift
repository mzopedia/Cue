import AppKit
import CueCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let state = AppState()
    private let hotKeys = GlobalHotKeyManager()
    private let captureService = CaptureService()
    private let pasteService = PasteService()
    private let toastHUD = ToastHUDController()

    private var statusItem: NSStatusItem?
    private var launcherPanel: FloatingPanel?
    private var capturePanel: FloatingPanel?
    private var settingsWindow: NSWindow?
    private var previousApp: NSRunningApplication?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMainMenu()
        wireCallbacks()
        setupStatusBarItem()
        registerHotKeys()
        installLocalKeyMonitor()

        let justUpdatedTag = state.updateService.startupHousekeeping()
        state.updateService.configureAutoCheck(enabled: state.settings.autoCheckUpdates)
        state.configureCuratedAutoCheck()

        // Gentle startup greeting HUD so the user immediately sees Cue is ready in the menu bar
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self else { return }
            if let tag = justUpdatedTag {
                self.toastHUD.show(message: "Cue 已更新至 \(tag)", duration: 2.5)
            } else {
                self.toastHUD.show(
                    message: "Cue 已就绪 · \(self.state.settings.launcherHotKey.display) 唤起 / \(self.state.settings.captureHotKey.display) 收存",
                    duration: 2.2
                )
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeys.unregisterAll()
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func wireCallbacks() {
        state.onSettingsChanged = { [weak self] in
            guard let self else { return }
            self.registerHotKeys()
            self.state.updateService.configureAutoCheck(enabled: self.state.settings.autoCheckUpdates)
            self.state.configureCuratedAutoCheck()
        }
        state.onDismissLauncher = { [weak self] in
            self?.hideLauncher(restoreFocus: true)
        }
        state.onDismissCapture = { [weak self] in
            self?.hideCapture(restoreFocus: true)
        }
        state.onOpenSettings = { [weak self] in
            self?.hideLauncher(restoreFocus: false)
            self?.openSettings()
        }
        state.onShowToast = { [weak self] msg in
            self?.toastHUD.show(message: msg)
        }
        state.onDeliverPrompt = { [weak self] text, autoPaste in
            guard let self else { return }
            let target = self.previousApp
            self.pasteService.deliver(
                text: text,
                autoPaste: autoPaste,
                targetApp: target,
                dismissUI: { [weak self] in
                    self?.launcherPanel?.orderOut(nil)
                },
                completion: { [weak self] outcome in
                    switch outcome {
                    case .pasted:
                        self?.toastHUD.show(message: "已粘贴")
                    case .copiedOnly(let needsAccessibility):
                        self?.toastHUD.show(
                            message: needsAccessibility ? "已复制（按 ⌘V 粘贴 · 授权后支持直贴）" : "已复制到剪贴板"
                        )
                    }
                }
            )
        }
    }

    // MARK: - Hidden Main Menu (enables ⌘V / ⌘C / ⌘X / ⌘A / ⌘Z in all text inputs)

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // Application menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Cue")
        let settingsItem = NSMenuItem(title: "设置…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "退出 Cue", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit menu (routes via responder chain to active NSTextField / NSTextView)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(NSMenuItem(title: "撤销", action: Selector(("undo:")), keyEquivalent: "z"))
        let redoItem = NSMenuItem(title: "重做", action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        let pastePlainItem = NSMenuItem(title: "粘贴并匹配样式", action: #selector(NSTextView.pasteAsPlainText(_:)), keyEquivalent: "v")
        pastePlainItem.keyEquivalentModifierMask = [.command, .option, .shift]
        editMenu.addItem(pastePlainItem)
        editMenu.addItem(NSMenuItem(title: "删除", action: #selector(NSText.delete(_:)), keyEquivalent: ""))
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(NSMenuItem(title: "关闭", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    // MARK: - Menu Bar

    private func setupStatusBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)
            let img = NSImage(systemSymbolName: "text.quote", accessibilityDescription: "Cue")?
                .withSymbolConfiguration(config)
            img?.isTemplate = true
            button.image = img
            button.toolTip = "Cue — 轻量化 Prompt 收藏盒"
        }

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        rebuildStatusMenu(menu)
    }

    private func rebuildStatusMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        var addedBanner = false
        if let ready = state.updateStatus.readyUpdate {
            let updateItem = NSMenuItem(
                title: "✦ 重启并更新 Cue 到 \(ready.tag)",
                action: #selector(menuInstallReadyUpdate),
                keyEquivalent: ""
            )
            updateItem.target = self
            menu.addItem(updateItem)
            addedBanner = true
        }
        if let pending = state.curatedSyncStatus.pendingUpdate {
            let promptUpdateItem = NSMenuItem(
                title: "✦ 拉取作者精选 Prompt（\(pending.menuSummary)）",
                action: #selector(menuApplyPendingCurated),
                keyEquivalent: ""
            )
            promptUpdateItem.target = self
            menu.addItem(promptUpdateItem)
            addedBanner = true
        }
        if addedBanner {
            menu.addItem(.separator())
        }

        let openItem = NSMenuItem(
            title: "打开 Cue（\(state.settings.launcherHotKey.display)）",
            action: #selector(menuOpenLauncher),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        let captureItem = NSMenuItem(
            title: "随手收存选中内容（\(state.settings.captureHotKey.display)）",
            action: #selector(menuTriggerCapture),
            keyEquivalent: ""
        )
        captureItem.target = self
        menu.addItem(captureItem)

        let newItem = NSMenuItem(
            title: "新建 Prompt…",
            action: #selector(menuCreateNew),
            keyEquivalent: ""
        )
        newItem.target = self
        menu.addItem(newItem)

        menu.addItem(.separator())

        let trusted = AccessibilityHelper.isTrusted
        let accessItem = NSMenuItem(
            title: trusted ? "✓ 自动粘贴与选区抓取已就绪" : "⚠️ 授权辅助功能以启用自动粘贴…",
            action: trusted ? nil : #selector(menuRequestAccessibility),
            keyEquivalent: ""
        )
        accessItem.target = self
        menu.addItem(accessItem)

        let syncCuratedItem = NSMenuItem(
            title: state.curatedSyncStatus.isBusy ? "正在同步作者精选 Prompt…" : "同步作者精选 Prompt…",
            action: state.curatedSyncStatus.isBusy ? nil : #selector(menuSyncCuratedPrompts),
            keyEquivalent: ""
        )
        syncCuratedItem.target = self
        menu.addItem(syncCuratedItem)

        let checkUpdateItem = NSMenuItem(
            title: "检查应用更新…",
            action: #selector(menuCheckForUpdates),
            keyEquivalent: ""
        )
        checkUpdateItem.target = self
        menu.addItem(checkUpdateItem)

        let settingsItem = NSMenuItem(
            title: "设置…",
            action: #selector(menuOpenSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let dataItem = NSMenuItem(
            title: "打开本地数据目录",
            action: #selector(menuOpenDataFolder),
            keyEquivalent: ""
        )
        dataItem.target = self
        menu.addItem(dataItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "退出 Cue",
            action: #selector(menuQuit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: - HotKeys

    private func registerHotKeys() {
        let launcherOK = hotKeys.register(action: .launcher, combo: state.settings.launcherHotKey) { [weak self] in
            self?.toggleLauncher()
        }
        let captureOK = hotKeys.register(action: .capture, combo: state.settings.captureHotKey) { [weak self] in
            self?.triggerQuickCapture()
        }
        state.launcherHotKeyConflict = !launcherOK
        state.captureHotKeyConflict = !captureOK
    }

    // MARK: - Launcher Panel (Scheme B)

    private func ensureLauncherPanel() -> FloatingPanel {
        if let existing = launcherPanel {
            return existing
        }
        let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 740, height: 460))
        panel.contentView = NSHostingView(rootView: LauncherView(state: state))
        panel.onResignKey = { [weak self] in
            self?.hideLauncher(restoreFocus: false)
        }
        launcherPanel = panel
        return panel
    }

    func toggleLauncher() {
        if let panel = launcherPanel, panel.isVisible {
            hideLauncher(restoreFocus: true)
            return
        }
        capturePanel?.orderOut(nil)
        rememberFrontmostExternalApp()
        state.prepareLauncherOpen()

        let panel = ensureLauncherPanel()
        panel.positionOnActiveScreen(size: NSSize(width: 740, height: 460), verticalRatioFromTop: 0.22)
        NSApp.activate(ignoringOtherApps: true)
        panel.presentAnimated()
    }

    func hideLauncher(restoreFocus: Bool) {
        launcherPanel?.dismissAnimated { [weak self] in
            if restoreFocus, let prev = self?.previousApp, prev.bundleIdentifier != Bundle.main.bundleIdentifier {
                prev.activate(options: [])
            }
        }
    }

    // MARK: - Quick Capture Panel (⌥⌘S)

    private func ensureCapturePanel() -> FloatingPanel {
        if let existing = capturePanel {
            return existing
        }
        let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 448, height: 344))
        panel.contentView = NSHostingView(rootView: QuickCaptureView(state: state))
        panel.onResignKey = { [weak self] in
            self?.hideCapture(restoreFocus: false)
        }
        capturePanel = panel
        return panel
    }

    func triggerQuickCapture() {
        launcherPanel?.orderOut(nil)
        let front = NSWorkspace.shared.frontmostApplication
        if front?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = front
        }

        captureService.captureContext(
            from: front,
            includeBrowserSource: state.settings.captureBrowserSource
        ) { [weak self] payload in
            guard let self else { return }
            self.state.prepareCapture(payload: payload)
            let panel = self.ensureCapturePanel()
            if let hosting = panel.contentView as? NSHostingView<QuickCaptureView> {
                hosting.layoutSubtreeIfNeeded()
                let fit = hosting.fittingSize
                panel.positionOnActiveScreen(
                    size: NSSize(width: 448, height: max(320, fit.height)),
                    verticalRatioFromTop: 0.16
                )
            } else {
                panel.positionOnActiveScreen(size: NSSize(width: 448, height: 344), verticalRatioFromTop: 0.16)
            }
            NSApp.activate(ignoringOtherApps: true)
            panel.presentAnimated()
        }
    }

    func hideCapture(restoreFocus: Bool) {
        capturePanel?.dismissAnimated { [weak self] in
            if restoreFocus, let prev = self?.previousApp, prev.bundleIdentifier != Bundle.main.bundleIdentifier {
                prev.activate(options: [])
            }
        }
    }

    // MARK: - Settings Window

    func openSettings() {
        if let existing = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 610),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.title = "Cue 设置"
        win.isReleasedWhenClosed = false
        win.contentView = NSHostingView(rootView: SettingsView(state: state))
        win.center()
        settingsWindow = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    // MARK: - Local Keyboard Monitor (IME-safe Spotlight navigation)

    private func installLocalKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }

            // Handle Capture Panel Escape & Cmd+Return cleanly
            if let cap = self.capturePanel, cap.isVisible, cap.isKeyWindow {
                if Self.isComposingIME(in: cap) { return event }
                let capFlags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                if event.keyCode == 53 { // Esc
                    self.hideCapture(restoreFocus: true)
                    return nil
                }
                if capFlags == .command && event.keyCode == 36 { // Cmd+Return
                    _ = self.state.saveCaptureDraft()
                    return nil
                }
                return event
            }

            // Handle Launcher Panel navigation & shortcuts
            guard let panel = self.launcherPanel, panel.isVisible, panel.isKeyWindow else {
                return event
            }

            // Never hijack arrows/Enter/Esc while user is composing Chinese/Japanese IME!
            if Self.isComposingIME(in: panel) {
                return event
            }

            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            // Esc: exit edit/variable mode first, then hide launcher
            if event.keyCode == 53 {
                if self.state.isEditing {
                    self.state.isEditing = false
                    self.state.isCreatingNew = false
                } else if self.state.isFillingVariables {
                    self.state.isFillingVariables = false
                } else {
                    self.hideLauncher(restoreFocus: true)
                }
                return nil
            }

            // Cmd+, opens Settings
            if flags == .command, event.charactersIgnoringModifiers == "," {
                self.hideLauncher(restoreFocus: false)
                self.openSettings()
                return nil
            }

            // While editing or filling variables, let native text editing work freely
            if self.state.isEditing || self.state.isFillingVariables {
                if self.state.isFillingVariables && flags == .command && event.keyCode == 36 {
                    self.state.submitVariableFill(copyOnly: false)
                    return nil
                }
                return event
            }

            // Arrow navigation & Ctrl+N / Ctrl+P
            if event.keyCode == 125 || (flags == .control && event.charactersIgnoringModifiers == "n") {
                self.state.moveSelection(delta: 1)
                return nil
            }
            if event.keyCode == 126 || (flags == .control && event.charactersIgnoringModifiers == "p") {
                self.state.moveSelection(delta: -1)
                return nil
            }

            // Shift+Return -> copy only; plain Return -> use selected even if focus left search field
            if event.keyCode == 36 && flags == .shift {
                self.state.useSelectedPrompt(copyOnly: true)
                return nil
            }
            if event.keyCode == 36 && flags.isEmpty {
                self.state.useSelectedPrompt(copyOnly: false)
                return nil
            }

            // Command shortcuts in browse mode
            if flags == .command, let ch = event.charactersIgnoringModifiers?.lowercased() {
                // Cmd+1..9 quick pick
                if let digit = Int(ch), (1...9).contains(digit) {
                    self.state.triggerQuickPick(index: digit - 1, copyOnly: false)
                    return nil
                }
                switch ch {
                case "n":
                    self.state.startCreateNewPrompt()
                    return nil
                case "e":
                    self.state.startEditSelected()
                    return nil
                case "p":
                    if let id = self.state.selectedPrompt?.id {
                        self.state.togglePin(id: id)
                    }
                    return nil
                case "c":
                    // If user highlighted text inside search or preview, let normal Cmd+C work!
                    if let tv = panel.firstResponder as? NSTextView, tv.selectedRange().length > 0 {
                        return event
                    }
                    self.state.useSelectedPrompt(copyOnly: true)
                    return nil
                default:
                    break
                }
                if event.keyCode == 51 { // Cmd+Backspace delete
                    if let id = self.state.selectedPrompt?.id {
                        self.state.deletePrompt(id: id)
                    }
                    return nil
                }
            }

            return event
        }
    }

    private static func isComposingIME(in window: NSWindow) -> Bool {
        if let tv = window.firstResponder as? NSTextView {
            return tv.hasMarkedText()
        }
        return false
    }

    private func rememberFrontmostExternalApp() {
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = front
        }
    }

    // MARK: - Menu Actions

    @objc private func menuOpenLauncher() {
        toggleLauncher()
    }

    @objc private func menuTriggerCapture() {
        triggerQuickCapture()
    }

    @objc private func menuCreateNew() {
        rememberFrontmostExternalApp()
        state.prepareLauncherOpen()
        state.startCreateNewPrompt()
        let panel = ensureLauncherPanel()
        panel.positionOnActiveScreen(size: NSSize(width: 740, height: 460), verticalRatioFromTop: 0.22)
        NSApp.activate(ignoringOtherApps: true)
        panel.presentAnimated()
    }

    @objc private func menuRequestAccessibility() {
        _ = AccessibilityHelper.requestPermissionPrompt()
        AccessibilityHelper.openAccessibilitySettings()
    }

    @objc private func menuOpenSettings() {
        openSettings()
    }

    @objc private func menuSyncCuratedPrompts() {
        state.syncCuratedPromptsManually()
    }

    @objc private func menuApplyPendingCurated() {
        state.applyPendingCuratedUpdate()
    }

    @objc private func menuCheckForUpdates() {
        state.checkForUpdatesManually()
        openSettings()
    }

    @objc private func menuInstallReadyUpdate() {
        state.installReadyUpdate()
    }

    @objc private func menuOpenDataFolder() {
        state.openDataFolder()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        state.refreshAccessibility()
        rebuildStatusMenu(menu)
    }
}
