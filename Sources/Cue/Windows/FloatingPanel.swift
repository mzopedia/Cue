import AppKit
import SwiftUI

final class FloatingPanel: NSPanel {
    var onResignKey: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isMovableByWindowBackground = true
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        animationBehavior = .utilityWindow
        hidesOnDeactivate = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if super.performKeyEquivalent(with: event) {
            return true
        }
        if event.type == .keyDown, let mainMenu = NSApp.mainMenu, mainMenu.performKeyEquivalent(with: event) {
            return true
        }
        return false
    }

    override func performClose(_ sender: Any?) {
        dismissAnimated()
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }

    func positionOnActiveScreen(size: NSSize, verticalRatioFromTop: CGFloat = 0.24) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else {
            setContentSize(size)
            center()
            return
        }

        let x = round(visibleFrame.midX - size.width / 2)
        let idealTopY = visibleFrame.maxY - visibleFrame.height * verticalRatioFromTop
        let y = round(max(visibleFrame.minY + 28, min(idealTopY - size.height, visibleFrame.maxY - size.height - 24)))
        setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    func presentAnimated() {
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }
    }

    func dismissAnimated(completion: (() -> Void)? = nil) {
        guard isVisible else {
            completion?()
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.10
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
            self?.alphaValue = 1
            completion?()
        })
    }
}
