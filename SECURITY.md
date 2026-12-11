# 安全与隐私说明

## 本地优先与最小权限设计

Cue 的设计目标是轻量、本地优先、行为完全可预期：

- **本地优先，仅保留两项可选的只读联网检查**：Cue 绝不上传你的 Prompt，不收集遥测数据，也不需要注册账号。仅有的两项联网行为均可在「设置」中各自独立关闭：
  1. 检查 `github.com/mzopedia/Cue/releases` 获取新版本应用（在独立缓存沙盒中严格校验 SHA-256 并通过 `codesign --verify --strict` 后才提示重启更新）。
  2. 从 `raw.githubusercontent.com/mzopedia/Cue/main/prompts/curated.json` 读取只读 JSON 以同步作者精选 Prompt（纯数据解析，不执行任何代码，非破坏式合并，与 App 发版解耦）。
- **绝不后台监听剪贴板**：与全量剪贴板管理工具不同，Cue **不会**在后台持续记录你复制的内容。仅在你主动按下随手收存快捷键（`⌥⌘S`）的那一刻，才读取当前选中文本（或回退读取当前剪贴板）。
- **明文可读本地存储**：所有 Prompt 与配置均保存在本机 `~/Library/Application Support/Cue/` 目录下的可读 JSON 文件中，随时可查看、备份或导出 Markdown。
- **最小系统权限**：
  - **辅助功能权限（可选）**：仅用于按 `⌥⌘S` 时抓取选中文本，以及按 `↩` 时自动合成 `⌘V` 粘贴回原应用。未授权时仍可安全复制到剪贴板后手动粘贴。
  - **自动化权限（可选）**：仅用于在浏览器中按 `⌥⌘S` 时读取当前标签页的标题与网址，以便记录出处，可在「设置」中随时关闭。
- **本机本地代码签名**：本地构建脚本会在你自己的 macOS 登录钥匙串生成每机唯一的自签证书（`Cue Local Codesign`），任何私钥绝不会提交到代码仓库。

## 漏洞上报方式

如果发现安全漏洞，请**不要**直接在公开的 GitHub Issue 中披露细节。

请通过 [GitHub Security Advisories](https://github.com/mzopedia/Cue/security/advisories/new) 私密提交复现步骤与受影响的 macOS 版本，我们会第一时间响应并在公开前完成修复。
