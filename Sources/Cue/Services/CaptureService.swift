import AppKit
import ApplicationServices
import CueCore
import Foundation

enum CaptureOrigin: String {
    case selection = "已捕获选中文本"
    case clipboard = "已读取剪贴板"
    case empty = "新建 Prompt"
}

struct CapturedPayload {
    var text: String
    var origin: CaptureOrigin
    var sourceApp: String?
    var sourceTitle: String?
    var sourceURL: String?
}

final class CaptureService {
    private static let safariBundleIDs: Set<String> = [
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview"
    ]

    private static let chromiumBundleIDs: Set<String> = [
        "com.google.Chrome",
        "com.google.Chrome.canary",
        "com.google.Chrome.beta",
        "company.thebrowser.Browser", // Arc
        "company.thebrowser.dia",     // Dia
        "com.brave.Browser",
        "com.microsoft.edgemac",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "ai.perplexity.comet",
        "com.openai.atlas",
        "org.chromium.Chromium"
    ]

    /// Captures selected text (or falls back to current clipboard) and active browser tab info without blocking UI.
    func captureContext(
        from frontmostApp: NSRunningApplication?,
        includeBrowserSource: Bool,
        completion: @escaping @MainActor (CapturedPayload) -> Void
    ) {
        let appName = frontmostApp?.localizedName
        let bundleID = frontmostApp?.bundleIdentifier
        let pid = frontmostApp?.processIdentifier
        let isSelf = bundleID == Bundle.main.bundleIdentifier

        DispatchQueue.global(qos: .userInitiated).async {
            var capturedText = ""
            var origin: CaptureOrigin = .empty

            if !isSelf {
                // Tier 1: Zero-side-effect Accessibility selected text query
                if AccessibilityHelper.isTrusted, let pid, let axText = Self.readAXSelectedText(pid: pid) {
                    capturedText = axText
                    origin = .selection
                }

                // Tier 2: Synthetic Cmd+C with full pasteboard backup & restore (works in browsers/Electron)
                if capturedText.isEmpty, AccessibilityHelper.isTrusted {
                    if let copied = Self.copySelectionPreservingClipboard() {
                        capturedText = copied
                        origin = .selection
                    }
                }
            }

            // Tier 3: Fallback to current clipboard text
            if capturedText.isEmpty {
                let clipText = Self.readCurrentClipboardText()
                if let clip = clipText, !clip.isEmpty {
                    capturedText = clip
                    origin = .clipboard
                }
            }

            // Browser URL & Title (bounded timeout, never hangs)
            var sourceTitle: String?
            var sourceURL: String?
            if includeBrowserSource, !isSelf, let bundleID {
                let tabInfo = Self.fetchBrowserTabInfo(bundleID: bundleID)
                sourceTitle = tabInfo?.title
                sourceURL = tabInfo?.url
            }

            let payload = CapturedPayload(
                text: capturedText,
                origin: origin,
                sourceApp: isSelf ? nil : appName,
                sourceTitle: sourceTitle,
                sourceURL: sourceURL
            )

            Task { @MainActor in
                completion(payload)
            }
        }
    }

    private static func readAXSelectedText(pid: pid_t) -> String? {
        let appElement = AXUIElementCreateApplication(pid)
        var focusedObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedObj) == .success,
              let focusedObj else {
            return nil
        }
        let focusedElement = focusedObj as! AXUIElement
        var selectedObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement, kAXSelectedTextAttribute as CFString, &selectedObj) == .success,
              let text = selectedObj as? String else {
            return nil
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func readCurrentClipboardText() -> String? {
        var text: String?
        DispatchQueue.main.sync {
            text = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return (text?.isEmpty == false) ? text : nil
    }

    private static func copySelectionPreservingClipboard() -> String? {
        struct SavedItem {
            let entries: [(NSPasteboard.PasteboardType, Data)]
        }

        var snapshot: [SavedItem] = []
        var initialChangeCount = 0

        DispatchQueue.main.sync {
            let pb = NSPasteboard.general
            initialChangeCount = pb.changeCount
            if let items = pb.pasteboardItems {
                snapshot = items.map { item in
                    let entries = item.types.compactMap { type -> (NSPasteboard.PasteboardType, Data)? in
                        guard let data = item.data(forType: type) else { return nil }
                        return (type, data)
                    }
                    return SavedItem(entries: entries)
                }
            }
        }

        // Wait briefly for user to lift Option/Cmd modifiers or post clean Cmd+C
        postCommandKey(virtualKey: 8) // kVK_ANSI_C = 8

        var copiedText: String?
        let deadline = Date().addingTimeInterval(0.18)
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 0.025)
            var changed = false
            DispatchQueue.main.sync {
                let pb = NSPasteboard.general
                if pb.changeCount != initialChangeCount {
                    changed = true
                    copiedText = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            if changed { break }
        }

        // Restore original clipboard cleanly if we changed it
        if copiedText != nil {
            DispatchQueue.main.sync {
                let pb = NSPasteboard.general
                pb.clearContents()
                if !snapshot.isEmpty {
                    let restored: [NSPasteboardItem] = snapshot.map { saved in
                        let item = NSPasteboardItem()
                        for (type, data) in saved.entries {
                            item.setData(data, forType: type)
                        }
                        return item
                    }
                    pb.writeObjects(restored)
                }
            }
        }

        guard let result = copiedText, !result.isEmpty else { return nil }
        return result
    }

    private static func postCommandKey(virtualKey: CGKeyCode) {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false)
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cgSessionEventTap)
        keyUp?.post(tap: .cgSessionEventTap)
    }

    private static func fetchBrowserTabInfo(bundleID: String) -> (url: String?, title: String?)? {
        let script: String
        if safariBundleIDs.contains(bundleID) {
            script = """
            tell application id "\(bundleID)"
                if (count of windows) > 0 then
                    set u to URL of current tab of front window
                    set t to name of current tab of front window
                    return u & "\n" & t
                end if
            end tell
            """
        } else if chromiumBundleIDs.contains(bundleID) {
            script = """
            tell application id "\(bundleID)"
                if (count of windows) > 0 then
                    set u to URL of active tab of front window
                    set t to title of active tab of front window
                    return u & "\n" & t
                end if
            end tell
            """
        } else {
            return nil
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
        } catch {
            return nil
        }

        // Strict timeout (~450ms) so Automation permission prompts or slow tabs never stall capture
        let sem = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in sem.signal() }
        if sem.wait(timeout: .now() + 0.45) == .timedOut {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }

        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        guard let raw = String(data: data, encoding: .utf8) else { return nil }
        let lines = raw.components(separatedBy: .newlines)
        let url = lines.first?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let title = lines.dropFirst().first?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        if url == nil && title == nil { return nil }
        return (url, title)
    }
}
