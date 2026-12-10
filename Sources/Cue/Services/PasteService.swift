import AppKit
import ApplicationServices
import Foundation

enum PasteOutcome {
    case pasted
    case copiedOnly(needsAccessibility: Bool)
}

@MainActor
final class PasteService {
    func deliver(
        text: String,
        autoPaste: Bool,
        targetApp: NSRunningApplication?,
        dismissUI: () -> Void,
        completion: @escaping @MainActor (PasteOutcome) -> Void
    ) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)

        dismissUI()

        if let targetApp, targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            targetApp.activate(options: [])
        }

        guard autoPaste else {
            completion(.copiedOnly(needsAccessibility: false))
            return
        }

        guard AccessibilityHelper.isTrusted else {
            completion(.copiedOnly(needsAccessibility: true))
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
            Self.postCommandV()
            completion(.pasted)
        }
    }

    private static func postCommandV() {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true) // kVK_ANSI_V = 9
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cgSessionEventTap)
        keyUp?.post(tap: .cgSessionEventTap)
    }
}
