<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Cue app icon" />
</p>

<h1 align="center">Cue</h1>

<p align="center">
  A lightweight, native macOS Prompt collector and instant launcher — bundled with the author's curated prompt library.<br />
  Capture great prompts while browsing the web, recall and paste them anywhere in two keystrokes.
</p>

<p align="center">
  English · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/mzopedia/Cue/actions/workflows/ci.yml"><img src="https://github.com/mzopedia/Cue/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/mzopedia/Cue/releases"><img src="https://img.shields.io/github/v/release/mzopedia/Cue?display_name=tag" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-007AFF" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-Native-F05138" alt="Native Swift" />
  <a href="LICENSE"><img src="https://img.shields.io/github/license/mzopedia/Cue" alt="MIT License" /></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/cue-launcher-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/cue-launcher-light.png" />
    <img src="docs/images/cue-launcher-light.png" width="760" alt="Cue Spotlight dual-pane launcher" />
  </picture>
</p>

## Why Cue?

Most clipboard managers watch everything you copy all day; most prompt libraries feel like heavy web apps or note editors. **Cue** is a ~1.7 MB pure Swift / SwiftUI / AppKit menu bar utility built for one focused loop:

1. **Spot a great prompt on X, Reddit, GitHub, or a blog** → highlight it and press `⌥⌘S`. Cue grabs the selection (without overwriting your clipboard) plus the active browser tab's URL & title, infers a clean name, and saves it on `↩`.
2. **Need it in ChatGPT, Claude, Cursor, or Terminal** → press `⌥⌘P`, search or pick with `↑↓` / `⌘1`–`⌘9`, and hit `↩` to paste straight back to your cursor.

<p align="center">
  <img src="docs/images/cue-capture.png" width="520" alt="Cue Quick Capture popover" />
</p>

## Features

- **Spotlight Dual-Pane Launcher (`⌥⌘P`)**: Native frosted-glass floating panel (adapts cleanly to macOS Light & Dark appearances), instant search, single-layer `#tag` & pin filters, and IME-safe keyboard navigation.
- **One-Keystroke Quick Capture (`⌥⌘S`)**: Reads selected text via Accessibility (falling back gracefully to current clipboard) and records source domain & URL from Safari, Chrome, Arc, Brave, Edge, and more.
- **Inline `{{variable}}` Fill**: Prompts containing `{{topic}}` or `{{language}}` automatically open a compact inline fill bar with live preview before pasting.
- **Inline Create & Edit (`⌘N` / `⌘E`)**: Edit titles, content, tags, and source links right inside the launcher without context switching.
- **Author's Curated Prompts (Decoupled from App Releases)**: Ships out of the box with the author's battle-tested prompts ([`prompts/README.md`](prompts/README.md)) instead of placeholder demos. Pull new or revised prompts directly from Git `main` anytime **without updating the app** — non-destructive merge never overwrites local edits and never resurrects deleted prompts.
- **Local-First & Zero Surveillance**: No accounts, no telemetry, and no background clipboard logging. Stored as readable JSON at `~/Library/Application Support/Cue/prompts.json` with one-click Markdown export.
- **Silent Verified App Updates**: Checks `github.com/mzopedia/Cue/releases/latest` (zero GitHub API rate limits), silently downloads & verifies SHA-256 in a sandbox, preserves your custom icon and local `Cue Local Codesign` certificate (so Accessibility permissions stay intact), and only shows a subtle **Restart to Update** pill once strict verification succeeds — applying updates via an atomic APFS cold-swap with automatic rollback. Completely independent from Prompt catalog sync.
- **Zero-Friction Install & Persistent Local Signing**: One command builds from source, creates a per-machine `Cue Local Codesign` certificate in your login keychain (so macOS Accessibility permissions survive rebuilds), atomically installs `/Applications/Cue.app`, and launches it.

## Author's Curated Prompts (Synced Independently from App Updates)

Alongside the macOS app, this repository publishes the author's own real-world prompts (source of truth: [`prompts/curated.json`](prompts/curated.json), full readable collection: [**`prompts/README.md`**](prompts/README.md)):

| Prompt | Tags | Variables | What it does |
|---|---|---|---|
| [需求对齐](prompts/README.md#align-goals) | `#编程` | — | Ask AI to restate your goals and problem in its own words before starting |
| [100x](prompts/README.md#first-principles-100x) | `#编程` | `{{ability}}` | First-principles exploration for a 100x capability jump without extra resources or trade-offs |
| [AI Agent 说明书瘦身](prompts/README.md#prune-agent-docs) | `#编程` | — | Audit `AGENTS.md` / skills / rules, convert enforceable prose to code/tests, and run blinded ablation evals |
| [优化产品动效](prompts/README.md#polish-motion) | `#编程` | `{{model1}}` `{{model2}}` | Audit every state transition for restrained, interruptible, full-frame Apple-grade motion |
| [优化用户体验](prompts/README.md#polish-ux) | `#编程` | `{{model1}}` `{{model2}}` | Systematically audit and refine UX around "keep complexity in the system, not on the user" |

**Prompt updates are completely decoupled from app releases**:
- Browse and copy directly from [`prompts/README.md`](prompts/README.md) even without installing the macOS app.
- Inside Cue, prompt sync reads `prompts/curated.json` directly from Git `main` — pull new or refined prompts anytime via the menu bar (**Sync Curated Prompts…**) or Settings **without upgrading Cue.app**.
- Strictly non-destructive: local modifications are preserved and deleted prompts are never re-added automatically (with an optional one-click restore in Settings).

**Contribute your own prompts**: Have a high-signal prompt you actually rely on every day? Submit it via the [Prompt Submission Form](https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml) or open a PR editing [`prompts/curated.json`](prompts/curated.json) directly (add optional `"author": "@your-handle"` to be credited in `prompts/README.md` and inside Cue — once merged, users receive it without an app update). See [CONTRIBUTING.md](CONTRIBUTING.md#contributing-a-prompt).

## Quick Install

### Option 1: Build & Install from Source (Recommended)

Requires only macOS 14+ and Xcode Command Line Tools (`xcode-select --install`) — no Xcode IDE or Homebrew required:

```bash
git clone https://github.com/mzopedia/Cue.git
cd Cue
bash ./build-cue.sh
```

What `build-cue.sh` does in one step:
1. Compiles the native Release binary with SwiftPM.
2. Generates the native macOS `AppIcon.icns` (or converts your own image via `--icon`).
3. Creates or reuses a per-machine self-signed certificate (`Cue Local Codesign`) in your login keychain so macOS Accessibility permissions stay intact across upgrades (touch ID / password prompt once; no `sudo`).
4. Verifies `codesign --verify --strict` in a `/tmp` sandbox, atomically replaces `/Applications/Cue.app` (with rollback on error), and launches Cue.

Useful flags:

```bash
# Use a custom app icon (adds macOS squircle mask automatically; preserved across upgrades)
bash ./build-cue.sh --icon ~/Pictures/icon.png

# Dry-run build & signature verification in /tmp without touching /Applications
bash ./build-cue.sh --stage-only

# Read-only health diagnostics (install, codesign, running state, local data)
bash ./build-cue.sh --doctor

# Uninstall /Applications/Cue.app (keeps your prompts in ~/Library/Application Support/Cue)
bash ./build-cue.sh --uninstall
```

### Option 2: Prebuilt Release

Download `Cue-v*-macOS-arm64.dmg` (or `.zip`) from [GitHub Releases](https://github.com/mzopedia/Cue/releases/latest) and verify the checksum:

```bash
shasum -a 256 --ignore-missing -c Cue-v*-SHA256SUMS.txt
```

> Public release builds are ad-hoc signed (not Apple-notarized). On first open, go to **System Settings → Privacy & Security → Open Anyway**, or build locally with `bash ./build-cue.sh` to sign with your own trusted `Cue Local Codesign` certificate.

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `⌥⌘P` | Toggle Cue launcher (customizable in Settings) |
| `⌥⌘S` | Quick capture selected text (or clipboard) & browser source |
| `↑` / `↓` or `⌃N` / `⌃P` | Navigate prompts (IME composition safe) |
| `↩` | Paste to previous app (prompts inline `{{variable}}` fill if present) |
| `⌘1`–`⌘9` | Instant pick & paste top 9 visible prompts |
| `⌘C` / `⇧↩` | Copy raw prompt without auto-pasting |
| `⌘E` / `⌘N` | Inline edit selected prompt / create new prompt |
| `⌘P` | Pin / unpin selected prompt |
| `⌘⌫` | Delete selected prompt |
| `⌘,` | Open Settings |
| `Esc` | Exit edit/variable mode or dismiss panel |

## Permissions & Privacy

- **Accessibility (optional)**: Enables reading selected text directly on `⌥⌘S` and auto-pasting on `↩`. Without it, `⌥⌘S` still captures your clipboard and `↩` copies prompts safely for manual `⌘V`. Grant once via Cue's menu bar icon → **Accessibility Settings**.
- **Automation (optional)**: Used only when pressing `⌥⌘S` in a browser to record the active tab's title and URL. Can be toggled off in Settings.
- **Data location**: `~/Library/Application Support/Cue/prompts.json`, `settings.json`, and `curated-sync.json`. Prompt data never leaves your Mac; the only optional read-only network requests are checking `github.com/mzopedia/Cue/releases` for app updates and fetching `raw.githubusercontent.com/mzopedia/Cue/main/prompts/curated.json` for the author's curated prompt catalog (each independently configurable in Settings). See [SECURITY.md](SECURITY.md).

## Development

```bash
# Run unit tests
swift test --disable-xctest

# Dry-run Release bundle check
bash ./build-cue.sh --stage-only --adhoc
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for architecture notes and contribution guidelines.

## License

Released under the [MIT License](LICENSE).
