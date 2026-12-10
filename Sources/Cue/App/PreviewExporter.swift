import AppKit
import CueCore
import SwiftUI

@MainActor
enum PreviewExporter {
    static func exportAll(to directoryPath: String) {
        let outDir = URL(fileURLWithPath: directoryPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let tmpStoreDir = FileManager.default.temporaryDirectory.appendingPathComponent("cue-preview-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpStoreDir) }

        let state = AppState(storage: PromptStorage(baseDirectory: tmpStoreDir))
        state.accessibilityGranted = true
        state.prompts = PromptItem.starterPrompts()
        state.selectedID = state.prompts.first?.id

        // 1. Launcher Light
        let launcherLight = makeBackdrop(dark: false, width: 860, height: 560) {
            LauncherView(state: state)
                .environment(\.colorScheme, .light)
                .environment(\.cueSnapshotMode, true)
                .shadow(color: Color.black.opacity(0.16), radius: 24, x: 0, y: 14)
        }
        renderWithHostingWindow(
            view: launcherLight,
            size: NSSize(width: 860, height: 560),
            dark: false,
            to: outDir.appendingPathComponent("cue-launcher-light.png")
        )

        // 2. Launcher Dark
        let launcherDark = makeBackdrop(dark: true, width: 860, height: 560) {
            LauncherView(state: state)
                .environment(\.colorScheme, .dark)
                .environment(\.cueSnapshotMode, true)
                .shadow(color: Color.black.opacity(0.50), radius: 28, x: 0, y: 16)
        }
        renderWithHostingWindow(
            view: launcherDark,
            size: NSSize(width: 860, height: 560),
            dark: true,
            to: outDir.appendingPathComponent("cue-launcher-dark.png")
        )

        // 3. Quick Capture (⌥⌘S) Light
        state.prepareCapture(payload: CapturedPayload(
            text: "请以一个挑剔但一针见血的产品总监视角，拆解 {{产品或想法}} 最致命的 3 个漏洞。不要客套，直接指出问题本质，并给出更轻量的替代方案。",
            origin: .selection,
            sourceApp: "Safari",
            sourceTitle: "X Post",
            sourceURL: "https://x.com/explore"
        ))
        state.captureDraftTitle = "毒舌产品总监"
        state.captureDraftTags = ["产品", "思考"]

        let captureLight = makeBackdrop(dark: false, width: 620, height: 470) {
            QuickCaptureView(state: state)
                .environment(\.colorScheme, .light)
                .environment(\.cueSnapshotMode, true)
                .shadow(color: Color.black.opacity(0.16), radius: 24, x: 0, y: 14)
        }
        renderWithHostingWindow(
            view: captureLight,
            size: NSSize(width: 620, height: 470),
            dark: false,
            to: outDir.appendingPathComponent("cue-capture.png")
        )
    }

    @ViewBuilder
    private static func makeBackdrop<Content: View>(
        dark: Bool,
        width: CGFloat,
        height: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            if dark {
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.10, blue: 0.14),
                        Color(red: 0.11, green: 0.13, blue: 0.18),
                        Color(red: 0.07, green: 0.09, blue: 0.13)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.22, green: 0.31, blue: 0.46, opacity: 0.42), .clear],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 520
                )
                RadialGradient(
                    colors: [Color(red: 0.28, green: 0.24, blue: 0.34, opacity: 0.26), .clear],
                    center: .bottomTrailing,
                    startRadius: 20,
                    endRadius: 480
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.89, green: 0.92, blue: 0.96),
                        Color(red: 0.95, green: 0.94, blue: 0.93),
                        Color(red: 0.86, green: 0.90, blue: 0.95)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.78, green: 0.85, blue: 0.96, opacity: 0.65), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 480
                )
                RadialGradient(
                    colors: [Color(red: 0.95, green: 0.90, blue: 0.86, opacity: 0.55), .clear],
                    center: .bottomTrailing,
                    startRadius: 10,
                    endRadius: 460
                )
            }

            content()
        }
        .frame(width: width, height: height)
    }

    private static func renderWithHostingWindow<V: View>(view: V, size: NSSize, dark: Bool, to url: URL) {
        let frame = NSRect(origin: NSPoint(x: -10000, y: -10000), size: size)
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = .clear
        window.isOpaque = false

        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        window.contentView = hosting
        window.orderBack(nil)

        // Allow SwiftUI ScrollView / TextField / LazyVStack layout & display passes to settle
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.12))
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))

        let scale = 2
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width) * scale,
            pixelsHigh: Int(size.height) * scale,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            window.orderOut(nil)
            return
        }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        window.orderOut(nil)

        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url, options: [.atomic])
        }
    }
}
