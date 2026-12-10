import AppKit
import CueCore
import SwiftUI

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

private struct CueSnapshotModeKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var cueSnapshotMode: Bool {
        get { self[CueSnapshotModeKey.self] }
        set { self[CueSnapshotModeKey.self] = newValue }
    }
}

struct GlassPanelChrome<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cueSnapshotMode) private var snapshotMode
    var cornerRadius: CGFloat = 18
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            if snapshotMode {
                (colorScheme == .dark
                    ? Color(red: 0.13, green: 0.14, blue: 0.17, opacity: 0.90)
                    : Color(red: 0.985, green: 0.988, blue: 0.996, opacity: 0.90))
            } else {
                VisualEffectBackground(material: colorScheme == .dark ? .hudWindow : .popover)

                // Subtle adaptive tint to unify glass legibility without muddy gradients
                (colorScheme == .dark
                    ? Color(white: 0.10, opacity: 0.28)
                    : Color(white: 1.0, opacity: 0.42))
            }

            content()
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.22), Color.white.opacity(0.08)]
                            : [Color.white.opacity(0.90), Color.black.opacity(0.09)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.8
                )
        )
    }
}

struct KeyCapBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5.5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.5)
            )
    }
}

struct CueHairlineDivider: View {
    @Environment(\.colorScheme) private var colorScheme
    var axis: Axis = .horizontal

    var body: some View {
        let stroke = colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.08)
        if axis == .horizontal {
            Rectangle().fill(stroke).frame(height: 0.5)
        } else {
            Rectangle().fill(stroke).frame(width: 0.5)
        }
    }
}

struct PromptHighlightedText: View {
    @Environment(\.colorScheme) private var colorScheme
    let content: String
    var variableValues: [String: String] = [:]

    var body: some View {
        buildAttributedText()
            .font(.system(size: 13.5, weight: .regular))
            .lineSpacing(5.5)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
    }

    private func buildAttributedText() -> Text {
        let segments = PromptEngine.segments(from: content)
        if segments.isEmpty {
            return Text("")
        }
        return segments.reduce(Text("")) { partial, segment in
            switch segment {
            case .text(let str):
                return partial + Text(str)
            case .variable(let name):
                let varAccent = colorScheme == .dark
                    ? Color(red: 0.45, green: 0.75, blue: 1.0)
                    : Color.accentColor
                if let val = variableValues[name], !val.isEmpty {
                    var attr = AttributedString(val)
                    attr.foregroundColor = varAccent
                    attr.font = .system(size: 13.5, weight: .semibold)
                    return partial + Text(attr)
                } else {
                    var attr = AttributedString(" {{\(name)}} ")
                    attr.foregroundColor = varAccent
                    attr.backgroundColor = varAccent.opacity(colorScheme == .dark ? 0.18 : 0.12)
                    attr.font = .system(size: 13, weight: .medium)
                    return partial + Text(attr)
                }
            }
        }
    }
}
