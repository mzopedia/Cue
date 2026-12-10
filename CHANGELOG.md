# Changelog

All notable changes to Cue will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-12-10

### Added
- **Silent Verified Auto-Updater (hakimi-style)**:
  - Probes `github.com/mzopedia/Cue/releases/latest` redirect (zero GitHub API rate-limit usage) on startup and periodically, plus manual check in Menu Bar & Settings.
  - Downloads and verifies release ZIP against `SHA256SUMS.txt` in an isolated cache sandbox, automatically preserves custom app icons, re-signs with the machine's persistent `Cue Local Codesign` certificate (keeping macOS Accessibility permissions intact), and runs `codesign --verify --strict`.
  - Surfaces a minimal **Restart to Update** pill in the Launcher top bar and Menu Bar **only after** full verification succeeds; silent failures never interrupt workflow and log stage diagnostics in Settings.
  - Installs via a detached APFS atomic cold-swap helper with automatic `.prev` rollback on error, orphan cache GC, and clean-environment relaunch.

## [0.1.1] - 2026-12-10

### Fixed
- Enabled standard macOS Edit menu shortcuts (`⌘V`, `⌥⇧⌘V`, `⌘C`, `⌘X`, `⌘A`, `⌘Z`, `⇧⌘Z`, `⌘W`) across all floating panels and text inputs (`LauncherView`, `QuickCaptureView`, and `SettingsView`).

### Improved
- Added subtle placeholder hint inside the inline Prompt editor body field.

## [0.1.0] - 2026-12-10

### Added
- Native macOS menu bar Prompt collector & launcher built with Swift, SwiftUI, and AppKit (zero external dependencies).
- **Spotlight-style Dual-Pane Launcher (`⌥⌘P`)**: translucent native glass panel with instant search, single-layer tag & pin filters, IME-safe keyboard navigation (`↑↓`, `⌘1`–`⌘9`, `↩` paste, `⌘C`/`⇧↩` copy), inline editing (`⌘E`/`⌘N`), and clickable source links.
- **Quick Capture (`⌥⌘S`)**: captures selected text (preserving your existing clipboard) or falls back to current clipboard, extracts active browser tab URL & title, infers a clean title, and lets you tag and save in one keystroke.
- **`{{variable}}` Placeholder Fill**: detects `{{variable}}` tokens and opens an inline fill bar with real-time preview before pasting.
- **Local-First Storage**: atomic human-readable JSON storage at `~/Library/Application Support/Cue/prompts.json` plus one-click Markdown export.
- **One-Command Build & Persistent Local Codesign (`build-cue.sh`)**: builds Release `.app`, generates a native CoreGraphics icon (with custom `--icon` support), creates/reuses a per-machine `Cue Local Codesign` certificate so macOS Accessibility permissions survive rebuilds, atomically swaps `/Applications/Cue.app` with rollback, and ships with `--doctor` diagnostics.
