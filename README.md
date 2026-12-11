<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Cue 应用图标" />
</p>

<h1 align="center">Cue</h1>

<p align="center">
  轻量、原生的 macOS Prompt 收藏与快取工具，内置作者实战精选 Prompt 库。<br />
  日常逛网页遇到好玩的 Prompt 随手一按收入库，在任何地方两下按键即可取出直贴。
</p>

<p align="center">
  <a href="https://github.com/mzopedia/Cue/actions/workflows/ci.yml"><img src="https://github.com/mzopedia/Cue/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/mzopedia/Cue/releases"><img src="https://img.shields.io/github/v/release/mzopedia/Cue?display_name=tag" alt="最新版本" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-007AFF" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-原生应用-F05138" alt="原生 Swift" />
  <a href="LICENSE"><img src="https://img.shields.io/github/license/mzopedia/Cue" alt="MIT 开源协议" /></a>
</p>

https://github.com/user-attachments/assets/e4cdd048-41b3-47f5-9a5c-bdda828aaff6

## 为什么做 Cue？

全量剪贴板工具会默默记录你复制的一切，而多数 Prompt 管理工具又做得像重型笔记软件。**Cue** 是一个仅约 `1.7 MB` 的纯原生 Swift / SwiftUI / AppKit 菜单栏小工具，只专注把「随手收 → 随手取」做到顺手、克制、好看：

1. **在 X、Reddit、GitHub 或博客刷到好 Prompt** → 划选文字按 `⌥⌘S`，自动抓取内容（不覆盖原有剪贴板）与当前浏览器网页标题和链接，自动起个干净名字，回车即入库。
2. **在 ChatGPT、Claude、Cursor 或终端要用时** → 按 `⌥⌘P` 唤起居中双栏毛玻璃浮窗，搜索或 `↑↓` / `⌘1`–`⌘9` 选中，回车直接粘贴回原光标位置。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/cue-launcher-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/cue-launcher-light.png" />
    <img src="docs/images/cue-launcher-light.png" width="760" alt="Cue 居中双栏检索面板" />
  </picture>
</p>

<p align="center">
  <img src="docs/images/cue-capture.png" width="520" alt="Cue 随手收存浮窗" />
</p>

## 特性

- **Spotlight 风格居中双栏检索 (`⌥⌘P`)**：原生毛玻璃质感 + 1px 细腻描边，自动跟随系统浅色/深色外观；左列极速搜索与单层 `#标签` / 置顶筛选，右栏完整阅读长 Prompt，且完全兼容中文输入法选词不抢按键。
- **快捷键一键收存 (`⌥⌘S`)**：优先直接抓取选中文本（保留原剪贴板），未选中时自动读取当前剪贴板；自动记录 Safari、Chrome、Arc、Brave、Edge 等浏览器当前页面出处。
- **`{{变量}}` 行内快捷填空**：当 Prompt 正文包含 `{{ability}}` 等占位符时，按回车直接在右侧弹出迷你填空条，实时预览替换效果后一键粘贴成品。
- **行内新建与编辑 (`⌘N` / `⌘E`)**：无需切换笨重窗口，直接在双栏面板里随手改标题、正文、标签或出处链接。
- **作者精选 Prompt 库（独立于 App 版本更新）**：仓库直接公开作者日常打磨的实战 Prompt（[`prompts/README.md`](prompts/README.md)），首次安装开箱即用；**无需升级 App**，随时可从菜单栏或设置页直接拉取 Git `main` 上新增与修订的 Prompt，增量合并不覆盖你的本地修改，也不复活已删除条目。
- **纯本地、零监控**：无账号、无遥测，也不后台持续监听剪贴板；数据以可读 JSON 保存在 `~/Library/Application Support/Cue/prompts.json`，支持一键导出 Markdown。
- **静默自动检测应用更新 + 原子冷替换**：参考 hakimi 更新体验，走公开页面探测最新 Release（零 GitHub API 限流），后台沙盒静默下载并严格校验 SHA-256、自动沿用自定义图标与本机 `Cue Local Codesign` 持久签名（升级不丢辅助功能权限）；**只有全部校验通过**才在顶栏与菜单栏亮起轻提示，点击后通过脱离式进程完成 APFS 原子换包与自动回滚重启。与 Prompt 库拉取完全解耦，各自独立开关。
- **一键本地构建与持久化签名**：单条命令即可编译、通过本机持久化证书签名（重新编译升级不丢系统辅助功能权限）、原子替换安装到 `/Applications/Cue.app` 并自动启动。

## 作者精选 Prompt（独立于 App 随时同步）

除了 macOS 客户端本身，这个仓库也直接维护作者本人日常高频使用的实战 Prompt（数据源为 [`prompts/curated.json`](prompts/curated.json)，完整正文可直接查看 [**`prompts/README.md`**](prompts/README.md)）：

| Prompt | 标签 | 变量占位符 | 解决什么问题 |
|---|---|---|---|
| [需求对齐](prompts/README.md#align-goals) | `#编程` | — | 开干前先让 AI 用自己的话复述你的目标与问题，防止理解跑偏 |
| [100x](prompts/README.md#first-principles-100x) | `#编程` | `{{ability}}` | 从第一性原理出发，不加资源、不降质量地探索系统 100 倍能力上限 |
| [AI Agent 说明书瘦身](prompts/README.md#prune-agent-docs) | `#编程` | — | 审计仓库内 `AGENTS.md` / skills / 规则文档，能转代码检查的转代码，并用盲测消融验证文字价值 |
| [优化产品动效](prompts/README.md#polish-motion) | `#编程` | `{{model1}}` `{{model2}}` | 按「状态变化」全面审查产品动效，做到苹果级克制、跟手、可打断与满帧 |
| [优化用户体验](prompts/README.md#polish-ux) | `#编程` | `{{model1}}` `{{model2}}` | 以「复杂留给系统，不要留给用户」为准则，系统性审查并修复交互体验 |

**Prompt 更新与应用更新完全分离**：
- 即使不装 App，也可以直接在 [`prompts/README.md`](prompts/README.md) 浏览复制。
- 在 Cue 中，Prompt 同步走 Git `main` 的 `prompts/curated.json`，与应用二进制 Release 完全解耦：作者往仓库新增或修订 Prompt 后，**无需等待或升级 App 版本**，点击菜单栏「**同步作者精选 Prompt…**」或顶栏轻提示即可一键增量合并。
- 合并策略严格非破坏：保留你在本地修改过的任何 Prompt，也不会反复塞回你手动删除过的条目（如需找回可在设置里一键恢复）。

**欢迎贡献你的 Prompt**：如果你也有日常高频自用、信息密度高的实战 Prompt，可以通过 [Prompt 投稿表单](https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml) 提交，或直接修改 [`prompts/curated.json`](prompts/curated.json) 提 PR（可选填 `"author": "@你的GitHub账号"`，合入后会在页面与 Cue 客户端中展示你的署名，所有用户无需升级 App 即可拉取）。详见 [CONTRIBUTING.md](CONTRIBUTING.md#贡献-prompt)。

## 快速安装

### 方式一：源码一键构建安装（推荐）

仅需 macOS 14+ 与系统命令行工具（`xcode-select --install`），无需安装完整 Xcode 或 Homebrew：

```bash
git clone https://github.com/mzopedia/Cue.git
cd Cue
bash ./build-cue.sh
```

`build-cue.sh` 会一站式完成：
1. 以 Release 模式编译纯原生二进制。
2. 生成原生 macOS 圆角应用图标（也支持 `--icon` 替换为任意本地图片）。
3. 首次在终端交互运行时，通过系统自带 `/usr/bin/openssl` 在登录钥匙串创建每机唯一的自签证书 **`Cue Local Codesign`**（仅需一次 Touch ID / 密码批准，无需 `sudo`）。之后无论怎么重新编译升级，macOS 的**辅助功能权限**都会持久保留。
4. 先在 `/tmp` 沙盒完成 `codesign --verify --strict` 校验，再原子替换 `/Applications/Cue.app`（异常自动回滚旧版）并自动启动。

常用参数：

```bash
# 指定自定义应用图标（自动添加 macOS 圆角留白遮罩，后续升级自动沿用）
bash ./build-cue.sh --icon ~/Pictures/icon.png

# 仅在 /tmp 沙盒试构建并验签，不动 /Applications
bash ./build-cue.sh --stage-only

# 只读健康诊断（应用安装、代码签名、运行状态、本地数据文件）
bash ./build-cue.sh --doctor

# 卸载 /Applications/Cue.app（默认保留 ~/Library/Application Support/Cue 里的 Prompt 数据）
bash ./build-cue.sh --uninstall
```

### 方式二：下载预编译安装包

前往 [GitHub Releases](https://github.com/mzopedia/Cue/releases/latest) 下载 `Cue-v*-macOS-arm64.dmg`（或 `.zip`），并可核对校验值：

```bash
shasum -a 256 --ignore-missing -c Cue-v*-SHA256SUMS.txt
```

> 公开安装包采用 ad-hoc 签名（未经 Apple 公证），首次打开若系统拦截，前往「**系统设置 → 隐私与安全性 → 仍要打开**」即可；更推荐方式一本地构建，自动使用你本机信任的 `Cue Local Codesign` 证书签名。

## 快捷键速查

| 快捷键 | 作用 |
|---|---|
| `⌥⌘P` | 唤起 / 收起 Cue 双栏检索面板（可在设置中修改） |
| `⌥⌘S` | 随手收存当前选中文本（或剪贴板）与浏览器出处 |
| `↑` / `↓` 或 `⌃N` / `⌃P` | 切换 Prompt（兼容中文输入法选词） |
| `↩` | 粘贴回原应用（含 `{{变量}}` 时先弹出填空条） |
| `⌘1`–`⌘9` | 直接取用前 9 条可见 Prompt |
| `⌘C` / `⇧↩` | 仅复制原文到剪贴板 |
| `⌘E` / `⌘N` | 行内编辑当前 Prompt / 新建 Prompt |
| `⌘P` | 置顶 / 取消置顶 |
| `⌘⌫` | 删除当前 Prompt |
| `⌘,` | 打开设置 |
| `Esc` | 退出编辑 / 填空模式，或收起浮窗 |

## 权限与隐私说明

- **辅助功能权限（可选）**：仅用于按 `⌥⌘S` 时直接抓选区，以及按 `↩` 时自动粘贴回原应用。未授权时仍可正常读取剪贴板并复制后手动 `⌘V`。从菜单栏 Cue 图标进入设置即可一键引导开启。
- **自动化权限（可选）**：仅在浏览器中按 `⌥⌘S` 时读取当前标签页标题与链接，可在设置中随时关闭。
- **数据存储**：`~/Library/Application Support/Cue/prompts.json`、`settings.json` 与 `curated-sync.json`，绝不上传本机 Prompt 数据；仅有的两项可选只读联网行为分别是检查 `github.com/mzopedia/Cue/releases` 应用更新，以及从 `raw.githubusercontent.com/mzopedia/Cue/main/prompts/curated.json` 拉取作者精选 Prompt（均可在设置中各自独立关闭）。详见 [SECURITY.md](SECURITY.md)。

## 本地开发与测试

```bash
# 运行核心单元测试
swift test --disable-xctest

# 沙盒构建与签名验证
bash ./build-cue.sh --stage-only --adhoc
```

更多目录结构与开发约定见 [CONTRIBUTING.md](CONTRIBUTING.md)，版本变更记录见 [CHANGELOG.md](CHANGELOG.md)。

## 开源协议

采用 [MIT License](LICENSE) 开源。
