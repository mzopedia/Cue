# 参与贡献

感谢对 Cue 的关注！Cue 的核心原则是：**轻快、原生、安静、克制**。无论是分享你的实战 Prompt，还是改进 macOS 客户端，都非常欢迎。

## 贡献 Prompt

Cue 的精选 Prompt 库走**精简、高密度、实战导向**路线，不堆砌全网搬运的「扮演资深专家」模板。如果你有日常反复自用、包含明确判断标准或可执行流程的 Prompt（且已去除项目私密信息），欢迎按以下任一方式投稿：

1. **零门槛表单投稿（无需 Git）**：直接填写 [Prompt 投稿表单](https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml)。
2. **直接提 PR（无需 macOS / Swift 环境）**：
   - 在 [`prompts/curated.json`](prompts/curated.json) 的 `prompts` 数组末尾追加一条记录：
     ```json
     {
       "slug": "your-prompt-slug",
       "title": "简短直观的标题",
       "summary": "一句话说明解决什么问题。",
       "author": "@你的GitHub账号",
       "tags": ["编程"],
       "content": "完整可复用的 Prompt 正文（动态项可用 {{变量名}} 占位）。"
     }
     ```
   - 本地可运行 `python3 scripts/render-prompts-readme.py --validate` 校验 JSON 结构。
   - 提交 PR！合入 `main` 后，GitHub Actions 会自动重新生成 [`prompts/README.md`](prompts/README.md)，所有 Cue 用户无需升级 App 即可直接拉取，并在出处栏展示你的署名（`精选 · @你的GitHub账号`）。

## 环境要求（客户端开发）

- macOS 14.0 及以上（Apple Silicon 或 Intel）
- Xcode Command Line Tools（`xcode-select --install`）——**不需要**安装完整 Xcode IDE

## 目录结构

```text
Cue/
├── Package.swift                 # SwiftPM 清单（CueCore 核心库 + Cue 客户端 + 单元测试）
├── build-cue.sh                  # 一键编译、持久化签名与原子安装脚本
├── prompts/
│   ├── curated.json              # 作者与社区精选 Prompt 唯一数据源（离线内置 + Git 独立同步）
│   └── README.md                 # 自动生成的可读总览页
├── scripts/
│   ├── codesign-helper.sh        # 登录钥匙串持久化自签证书（Cue Local Codesign）辅助脚本
│   ├── make-icon.swift           # CoreGraphics 原生图标生成器（支持 --icon 自定义图标）
│   ├── render-prompts-readme.py  # 由 curated.json 校验并生成 prompts/README.md
│   └── doctor.sh                 # 只读健康诊断脚本
├── Sources/
│   ├── CueCore/                  # 纯 Foundation 模型、{{变量}} 引擎、检索排序、存储与精选合并
│   └── Cue/                      # AppKit / SwiftUI 浮窗、全局热键、抓选区、直贴与更新服务
└── Tests/
    └── CueCoreTests/             # Swift Testing 核心单元测试
```

## 本地开发流程

1. **运行单元测试**：
   ```bash
   swift test --disable-xctest
   ```
2. **沙盒试构建与验签**（不改动 `/Applications/Cue.app`）：
   ```bash
   bash ./build-cue.sh --stage-only --adhoc
   ```
3. **编译并安装到 `/Applications/Cue.app`**：
   ```bash
   bash ./build-cue.sh
   ```
4. **只读健康诊断**：
   ```bash
   bash ./build-cue.sh --doctor
   ```

## 开发约定

- **保持轻量**：不引入第三方 Swift 依赖包，不常驻重型后台进程。
- **兼容独立命令行工具链**：确保仅安装 `xcode-select` CommandLineTools 即可编译通过（避免依赖仅 Xcode 提供的 SwiftUI 宏插件，视图状态统一使用 `ObservableObject`）。
- **原生 macOS 视觉克制**：跟随系统浅色/深色外观，使用原生毛玻璃材质（`NSVisualEffectView`）、1px 细描边与克制强调色，不堆砌花哨渐变或发光特效。
- **兼容中文输入法（IME）**：处理方向键、回车、Esc 等快捷键时，必须尊重 `NSTextView.hasMarkedText()` 组字状态，不抢输入法选词。
- **核心逻辑附带测试**：凡涉及 `CueCore`（解析、排序、存储、精选合并等）的改动，请在 `Tests/CueCoreTests/` 补充对应单元测试。
