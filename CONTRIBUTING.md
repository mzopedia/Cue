# Contributing to Cue

Thanks for your interest in Cue! Cue aims to stay fast, native, quiet, and visually refined on macOS.

## Requirements

- macOS 14.0 or later (Apple Silicon or Intel)
- Xcode Command Line Tools (`xcode-select --install`) — full Xcode IDE is **not** required

## Project Layout

```text
Cue/
├── Package.swift                 # SwiftPM manifest (CueCore library + Cue app + CueCoreTests)
├── build-cue.sh                  # One-command Release build, persistent sign, atomic install
├── scripts/
│   ├── codesign-helper.sh        # Per-machine "Cue Local Codesign" login keychain helper
│   ├── make-icon.swift           # CoreGraphics AppIcon.icns generator (+ custom --icon support)
│   └── doctor.sh                 # Read-only health check
├── Sources/
│   ├── CueCore/                  # Pure Foundation models, {{variable}} engine, search, storage
│   └── Cue/                      # AppKit / SwiftUI floating panels, hotkeys, capture & paste
└── Tests/
    └── CueCoreTests/             # Swift Testing unit suite
```

## Development Workflow

1. **Run unit tests**:
   ```bash
   swift test --disable-xctest
   ```
2. **Dry-run build & verify bundle** (does not touch `/Applications/Cue.app`):
   ```bash
   bash ./build-cue.sh --stage-only --adhoc
   ```
3. **Install locally to `/Applications/Cue.app`**:
   ```bash
   bash ./build-cue.sh
   ```
4. **Run read-only diagnostics**:
   ```bash
   bash ./build-cue.sh --doctor
   ```

## Guidelines

- **Stay lightweight**: Avoid adding third-party Swift packages or heavy background daemons unless strictly necessary.
- **CommandLineTools compatibility**: Keep `Cue` buildable with standalone `xcode-select` CommandLineTools (avoid relying on Xcode-only SwiftUI macro plugins like `@State` macro on newer SDKs; keep view state in `ObservableObject`).
- **Native macOS aesthetics**: Follow system Light/Dark appearances with native vibrancy (`NSVisualEffectView`), subtle hairlines, and restrained accent color — no loud gradients or neon glows.
- **IME-safe keyboard shortcuts**: Always respect active input method composition (`NSTextView.hasMarkedText()`) when handling navigation keys.
- **Add tests for core logic**: Any changes to `CueCore` (parsing, ranking, storage) should include unit tests in `Tests/CueCoreTests/`.
