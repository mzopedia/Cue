## 改动说明

- 本次 PR 修改了什么？为什么这样改？

## 如果贡献 Prompt（仅修改 `prompts/curated.json`）

- [ ] 已填写简短唯一的 `slug`、清晰的 `title`、`summary`、`tags` 与可复用的 `content`（动态项善用 `{{变量}}`）
- [ ] 可选：已填写 `"author": "@你的GitHub账号"` 以便在 Cue 与 `prompts/README.md` 中展示署名
- [ ] 确认这是你日常高频自用的实战 Prompt，且不含私密或敏感信息
- [ ] 已运行 `python3 scripts/render-prompts-readme.py --validate` 校验通过（合入 `main` 后会自动重生成 `prompts/README.md`）

## 如果修改 Cue 客户端代码

- [ ] `swift test --disable-xctest` 全部通过
- [ ] `bash ./build-cue.sh --stage-only --adhoc` 构建并验签通过
- [ ] 已在 macOS 浅色与深色外观下核对界面效果（如有 UI 改动）
- [ ] 已检查中文输入法（IME）选词与键盘导航不冲突（如有快捷键改动）
