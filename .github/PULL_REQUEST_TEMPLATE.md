## Summary

- What does this PR change and why?

## If contributing a Prompt (`prompts/curated.json`)

- [ ] Added a concise, unique `slug`, clear `title`, `summary`, `tags`, and reusable `content` (using `{{variable}}` where helpful)
- [ ] Optional: added `"author": "@your-handle"` for attribution in Cue and `prompts/README.md`
- [ ] Confirmed this is a real prompt you actively use (no private/sensitive info)
- [ ] Validated with `python3 scripts/render-prompts-readme.py --validate` (note: `prompts/README.md` will auto-regenerate on merge to `main`)

## If changing Cue app code

- [ ] `swift test --disable-xctest` passes
- [ ] `bash ./build-cue.sh --stage-only --adhoc` passes
- [ ] Verified in both macOS Light and Dark appearances (if UI changed)
- [ ] Checked IME input behavior when navigating with keyboard (if shortcuts changed)
