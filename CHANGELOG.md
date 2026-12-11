# 更新日志

本文件记录 Cue 的所有重要版本变更，遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 风格与[语义化版本](https://semver.org/lang/zh-CN/)规范。

## [0.3.0] - 2026-12-11

### 新增
- **作者精选 Prompt 库（`prompts/`）**：
  - 将原本的 4 条占位示例替换为作者实战自用的 5 条 Prompt（`需求对齐`、`100x`、`AI Agent 说明书瘦身`、`优化产品动效`、`优化用户体验`），统一以 `prompts/curated.json` 为数据源并自动生成可读文档 `prompts/README.md`。
  - 构建脚本在打包时自动将 `prompts/curated.json` 内置到 `Cue.app/Contents/Resources/curated-prompts.json`，新安装首次启动即可离线开箱使用。
- **独立于应用版本的 Git Prompt 同步**：
  - 直接从 Git `main` 分支拉取 `prompts/curated.json`（支持 HTTP `ETag` 条件请求，无 GitHub API 限流），用户**无需升级 Cue.app** 即可随时拉取新增与修订的 Prompt。
  - 严格非破坏式增量合并：仅更新用户未修改过的精选条目（保留原 `id`、置顶状态与使用记录），绝不覆盖本地修改，绝不复活已删除条目（设置内提供一键恢复），并自动就地关联历史同正文条目避免重复。
  - 设置页拆分为独立的「**作者精选 Prompt**」与「**应用更新**」区块，拥有各自独立的自动检测开关、菜单栏入口，以及检测到新精选时的顶栏轻提示胶囊。
- **社区 Prompt 贡献与署名流程**：
  - 支持在 `prompts/curated.json` 中为单条 Prompt 配置可选 `"author"` 署名（在 `prompts/README.md` 及 Cue 客户端出处栏自动显示为 `精选 · @handle`）。
  - 新增 GitHub Prompt 投稿表单（`.github/ISSUE_TEMPLATE/submit_prompt.yml`）、PR 检查项、设置页直达「投稿你的 Prompt ↗」入口，以及 `main` 分支变更自动重生成 `prompts/README.md` 的工作流。

## [0.2.0] - 2026-12-10

### 新增
- **静默校验自动更新（参考 hakimi 体验）**：
  - 启动后与定时探测 `github.com/mzopedia/Cue/releases/latest` 重定向（零 GitHub API 限流），并支持菜单栏与设置页手动检查。
  - 在独立缓存沙盒内静默下载并严格核对 `SHA256SUMS.txt`、自动沿用自定义应用图标、使用本机持久化证书 `Cue Local Codesign` 重新签名（不丢辅助功能权限）并通过 `codesign --verify --strict` 校验。
  - 仅在全部校验通过后才在检索面板顶栏与菜单栏亮起轻提示；后台静默失败不打断工作，并在设置页展示明确阶段诊断。
  - 通过脱离式辅助进程完成 APFS 原子冷替换与异常 `.prev` 自动回滚，同时清理遗留缓存并以干净环境重启。

## [0.1.1] - 2026-12-10

### 修复
- 为所有浮窗与文本输入框（`LauncherView`、`QuickCaptureView`、`SettingsView`）启用标准 macOS 编辑快捷键（`⌘V`、`⌥⇧⌘V`、`⌘C`、`⌘X`、`⌘A`、`⌘Z`、`⇧⌘Z`、`⌘W`）。

### 改进
- 行内编辑器的 Prompt 正文输入区增加轻提示占位文案。

## [0.1.0] - 2026-12-10

### 新增
- 纯原生 Swift / SwiftUI / AppKit 打造的 macOS 菜单栏 Prompt 收藏与快取工具（零第三方依赖）。
- **Spotlight 风格居中双栏检索面板（`⌥⌘P`）**：原生毛玻璃材质，支持极速检索、单层 `#标签` 与置顶筛选、兼容中文输入法的键盘导航（`↑↓`、`⌘1`–`⌘9`、`↩` 直贴、`⌘C`/`⇧↩` 仅复制）、行内新建与编辑（`⌘N`/`⌘E`）以及可点击出处链接。
- **一键随手收存（`⌥⌘S`）**：通过辅助功能直接抓选区（保留原剪贴板）或回退读剪贴板，自动抓取主流浏览器当前标签页标题与网址并智能命名，回车入库。
- **`{{变量}}` 行内快捷填空**：自动识别 Prompt 中的 `{{变量}}` 占位符，弹出迷你填空条实时预览替换结果后一键粘贴。
- **纯本地 JSON 存储**：数据原子写入 `~/Library/Application Support/Cue/prompts.json`，支持一键导出 Markdown。
- **一键构建与持久化签名（`build-cue.sh`）**：编译 Release 应用包、CoreGraphics 生成原生图标（支持 `--icon` 自定义）、自动创建/复用本机 `Cue Local Codesign` 持久签名证书（重装升级不丢系统权限）、APFS 原子替换 `/Applications/Cue.app`，并内置 `--doctor` 健康检查。
