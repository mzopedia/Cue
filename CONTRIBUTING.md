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
├── prompts/
│   ├── curated.json              # Author's curated prompts (single source of truth for Git sync & first launch)
│   └── README.md                 # Auto-rendered human-readable catalog for GitHub browsing
├── scripts/
│   ├── codesign-helper.sh        # Per-machine "Cue Local Codesign" login keychain helper
│   ├── make-icon.swift           # CoreGraphics AppIcon.icns generator (+ custom --icon support)
│   ├── render-prompts-readme.py  # Generates prompts/README.md from prompts/curated.json
│   └── doctor.sh                 # Read-only health check
├── Sources/
│   ├── CueCore/                  # Pure Foundation models, {{variable}} engine, search, storage, curated sync
│   └── Cue/                      # AppKit / SwiftUI floating panels, hotkeys, capture, paste & sync services
└── Tests/
    └── CueCoreTests/             # Swift Testing unit suite
```

## Contributing a Prompt

Cue's curated prompt library is intentionally small, high-signal, and battle-tested. Contributions are very welcome if your prompt is something you genuinely use repeatedly (rather than generic "Act as an expert" templates), has clear constraints or workflow steps, and removes any private/project-specific details.

Two ways to contribute:

1. **No Git needed**: Fill out the [Submit a Prompt Issue Form](https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml).
2. **Direct PR** (no macOS / Swift toolchain required):
   - Append an entry to `prompts` in [`prompts/curated.json`](prompts/curated.json):
     ```json
     {
       "slug": "your-prompt-slug",
       "title": "Short Clear Title",
       "summary": "One sentence on what problem it solves.",
       "author": "@your-github-handle",
       "tags": ["编程"],
       "content": "Full reusable prompt body (use {{variable}} for fill-in slots)."
     }
     ```
   - Validate locally with `python3 scripts/render-prompts-readme.py --validate`.
   - Open a PR! Once merged to `main`, GitHub Actions automatically updates `prompts/README.md`, and Cue users can pull your prompt (with your `@handle` attribution) without updating the app.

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
