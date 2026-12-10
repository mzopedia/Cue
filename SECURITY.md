# Security Policy

## Privacy & Local-First Design

Cue is designed to stay lightweight, local-first, and predictable:

- **Local-first with minimal optional update checks**: Cue never uploads prompts, collects telemetry, or requires any account. The only optional network request is checking `github.com/mzopedia/Cue/releases` for new versions (can be disabled anytime in Settings). Every update package is strictly SHA-256 verified and `codesign --verify --strict` checked in an isolated cache sandbox before prompting you to restart.
- **No background clipboard surveillance**: Unlike general clipboard history managers, Cue does **not** continuously monitor your clipboard. It only reads selected text (or your current clipboard as fallback) at the exact moment you trigger Quick Capture (`⌥⌘S`).
- **Local plain-JSON storage**: All prompts and settings live locally under `~/Library/Application Support/Cue/`.
- **Minimal system permissions**:
  - **Accessibility** (optional): Used solely to read selected text on `⌥⌘S` and synthesize `⌘V` when auto-pasting a chosen prompt. Without it, Cue safely copies prompts to your clipboard for manual paste.
  - **Automation** (optional): Used solely on `⌥⌘S` to read the active browser tab's title and URL when recording prompt provenance. Can be disabled anytime in Settings.
- **Local code signing**: The build script can generate a per-machine self-signed certificate (`Cue Local Codesign`) stored only in your own macOS login keychain. No private keys are ever committed to this repository.

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report vulnerabilities privately through [GitHub Security Advisories](https://github.com/mzopedia/Cue/security/advisories/new) with reproduction steps and affected macOS version. We will acknowledge reports promptly and coordinate a fix before public disclosure.
