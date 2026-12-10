<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Cue 应用图标" />
</p>

<h1 align="center">Cue</h1>

<p align="center">
  轻量、原生的 macOS Prompt 收藏与快取工具。<br />
  日常逛网页遇到好玩的 Prompt 随手一按收入库，在任何地方两下按键即可取出直贴。
</p>

<p align="center">
  <a href="README.md">English</a> · 简体中文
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
    <img src="docs/images/cue-launcher-light.png" width="760" alt="Cue 居中双栏检索面板" />
  </picture>
</p>

## 为什么做 Cue？

全量剪贴板工具会默默记录你复制的一切，而多数 Prompt 管理工具又做得像重型笔记软件。**Cue** 是一个仅约 `1.7 MB` 的纯原生 Swift / SwiftUI / AppKit 菜单栏小工具，只专注把「随手收 → 随手取」做到顺手、克制、好看：

1. **在 X、Reddit、GitHub 或博客刷到好 Prompt** → 划选文字按 `⌥⌘S`，自动抓取内容（不覆盖原有剪贴板）与当前浏览器网页标题和链接，自动起个干净名字，回车即入库。
2. **在 ChatGPT、Claude、Cursor 或终端要用时** → 按 `⌥⌘P` 唤起居中双栏毛玻璃浮窗，搜索或 `↑↓` / `⌘1`–`⌘9` 选中，回车直接粘贴回原光标位置。

<p align="center">
  <img src="docs/images/cue-capture.png" width="520" alt="Cue 随手收存浮窗" />
</p>

## 特性

- **Spotlight 风格居中双栏检索 (`⌥⌘P`)**：原生毛玻璃质感 + 1px 细腻描边，自动跟随系统浅色/深色外观；左列极速搜索与单层 `#标签` / 置顶筛选，右栏完整阅读长 Prompt，且完全兼容中文输入法选词不抢按键。
- **快捷键一键收存 (`⌥⌘S`)**：优先直接抓取选中文本（保留原剪贴板），未选中时自动读取当前剪贴板；自动记录 Safari、Chrome、Arc、Brave、Edge 等浏览器当前页面出处。
- **`{{变量}}` 行内快捷填空**：当 Prompt 正文包含 `{{产品或想法}}` 等占位符时，按回车直接在右侧弹出迷你填空条，实时预览替换效果后一键粘贴成品。
- **行内新建与编辑 (`⌘N` / `⌘E`)**：无需切换笨重窗口，直接在双栏面板里随手改标题、正文、标签或出处链接。
- **纯本地、零监控**：无账号、无遥测，也不后台持续监听剪贴板；数据以可读 JSON 保存在 `~/Library/Application Support/Cue/prompts.json`，支持一键导出 Markdown。
- **静默自动检测更新 + 原子冷替换**：参考 hakimi 更新体验，走公开页面探测最新版本（零 GitHub API 限流），后台沙盒静默下载并严格校验 SHA-256、自动沿用自定义图标与本机 `Cue Local Codesign` 持久签名（升级不丢辅助功能权限）；**只有全部校验通过**才在顶栏与菜单栏亮起轻提示，点击后通过脱离式进程完成 APFS 原子换包与自动回滚重启。
- **一键本地构建与持久化签名**：单条命令即可编译、通过本机持久化证书签名（重新编译升级不丢系统辅助功能权限）、原子替换安装到 `/Applications/Cue.app` 并自动启动。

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

### 方式二：下载预编译 Release

前往 [GitHub Releases](https://github.com/mzopedia/Cue/releases/latest) 下载 `Cue-v*-macOS-arm64.dmg`（或 `.zip`），并可核对校验值：

```bash
shasum -a 256 --ignore-missing -c Cue-v*-SHA256SUMS.txt
```

> 公开 Release 包采用 ad-hoc 签名（未经 Apple 公证），首次打开若系统拦截，前往「**系统设置 → 隐私与安全性 → 仍要打开**」即可；更推荐方式一本地构建，自动使用你本机信任的 `Cue Local Codesign` 证书签名。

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
- **数据存储**：`~/Library/Application Support/Cue/prompts.json` 与 `settings.json`，绝不上传本机 Prompt 数据；唯一可选联网行为是检查 `github.com/mzopedia/Cue/releases` 更新（可在设置关闭）。详见 [SECURITY.md](SECURITY.md)。

## 本地开发与测试

```bash
# 运行核心单元测试
swift test --disable-xctest

# 沙盒构建与签名验证
bash ./build-cue.sh --stage-only --adhoc
```

更多目录结构与开发约定见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 许可证

采用 [MIT License](LICENSE) 开源。
