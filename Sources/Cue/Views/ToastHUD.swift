import AppKit
import SwiftUI

@MainActor
final class ToastHUDController {
    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    func show(message: String, duration: TimeInterval = 1.45) {
        hideWorkItem?.cancel()

        let hosting = NSHostingView(rootView: ToastPillView(message: message))
        hosting.layoutSubtreeIfNeeded()
        let fitting = hosting.fittingSize
        let size = NSSize(width: max(120, fitting.width), height: max(36, fitting.height))

        let hud: NSPanel
        if let existing = panel {
            hud = existing
        } else {
            let p = NSPanel(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = .statusBar
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.ignoresMouseEvents = true
            panel = p
            hud = p
        }

        hud.contentView = hosting
        positionTopCenter(hud: hud, size: size)

        hud.alphaValue = 0
        hud.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            hud.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self] in
            guard let self, let hud = self.panel else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.20
                hud.animator().alphaValue = 0
            }, completionHandler: {
                hud.orderOut(nil)
            })
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    private func positionTopCenter(hud: NSPanel, size: NSSize) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let x = round(visible.midX - size.width / 2)
        let y = round(visible.maxY - size.height - 26)
        hud.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }
}

private struct ToastPillView: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            ZStack {
                VisualEffectBackground(material: colorScheme == .dark ? .hudWindow : .popover)
                (colorScheme == .dark ? Color(white: 0.12, opacity: 0.35) : Color(white: 1.0, opacity: 0.55))
            }
        )
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.10),
                    lineWidth: 0.7
                )
        )
        .fixedSize()
    }
}
