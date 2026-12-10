import Foundation

public struct HotKeyCombo: Codable, Equatable, Hashable, Sendable {
    /// Carbon virtual keyCode (e.g. 35 = P, 1 = S, 49 = Space)
    public var keyCode: UInt32
    /// Carbon modifier flags (cmdKey = 256, shiftKey = 512, optionKey = 2048, controlKey = 4096)
    public var carbonModifiers: UInt32
    /// Human-readable symbol string like "⌥⌘P"
    public var display: String

    public init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }

    // Carbon modifier masks (match HIToolbox/Events.h)
    public static let cmdMask: UInt32 = 1 << 8     // 256
    public static let shiftMask: UInt32 = 1 << 9   // 512
    public static let optionMask: UInt32 = 1 << 11 // 2048
    public static let controlMask: UInt32 = 1 << 12 // 4096

    // Default: ⌥⌘P (keyCode 35 = kVK_ANSI_P)
    public static let defaultLauncher = HotKeyCombo(
        keyCode: 35,
        carbonModifiers: optionMask | cmdMask,
        display: "⌥⌘P"
    )

    // Default: ⌥⌘S (keyCode 1 = kVK_ANSI_S)
    public static let defaultCapture = HotKeyCombo(
        keyCode: 1,
        carbonModifiers: optionMask | cmdMask,
        display: "⌥⌘S"
    )

    public static let launcherPresets: [HotKeyCombo] = [
        .defaultLauncher,
        HotKeyCombo(keyCode: 49, carbonModifiers: optionMask, display: "⌥Space"),
        HotKeyCombo(keyCode: 35, carbonModifiers: shiftMask | cmdMask, display: "⇧⌘P"),
        HotKeyCombo(keyCode: 40, carbonModifiers: optionMask | cmdMask, display: "⌥⌘K"),
        HotKeyCombo(keyCode: 9, carbonModifiers: optionMask | cmdMask, display: "⌥⌘V")
    ]

    public static let capturePresets: [HotKeyCombo] = [
        .defaultCapture,
        HotKeyCombo(keyCode: 8, carbonModifiers: optionMask | cmdMask, display: "⌥⌘C"),
        HotKeyCombo(keyCode: 1, carbonModifiers: controlMask | optionMask, display: "⌃⌥S"),
        HotKeyCombo(keyCode: 17, carbonModifiers: optionMask | cmdMask, display: "⌥⌘T")
    ]
}

public struct CueSettings: Codable, Equatable, Sendable {
    public var launcherHotKey: HotKeyCombo
    public var captureHotKey: HotKeyCombo
    public var autoPasteOnSelect: Bool
    public var promptVariablesBeforePaste: Bool
    public var captureBrowserSource: Bool

    public init(
        launcherHotKey: HotKeyCombo = .defaultLauncher,
        captureHotKey: HotKeyCombo = .defaultCapture,
        autoPasteOnSelect: Bool = true,
        promptVariablesBeforePaste: Bool = true,
        captureBrowserSource: Bool = true
    ) {
        self.launcherHotKey = launcherHotKey
        self.captureHotKey = captureHotKey
        self.autoPasteOnSelect = autoPasteOnSelect
        self.promptVariablesBeforePaste = promptVariablesBeforePaste
        self.captureBrowserSource = captureBrowserSource
    }
}
