<!-- This file is auto-generated from prompts/curated.json. Edit curated.json instead. -->

# Cue 精选 Prompt 库（by mzopedia & 社区贡献者）

这里是 Cue 作者日常实战收集与打磨的个人 Prompt 集（也欢迎你投稿自己高频自用的好 Prompt），既可以直接在这里浏览复制，也会作为 Cue 新安装时的默认精选库。

> **独立于 App 版本更新**：在 Cue 中，你无需升级应用，随时可以通过菜单栏「**同步作者精选 Prompt…**」或「**设置 → 作者精选 Prompt → 拉取最新 Prompt**」直接从 Git `main` 分支拉取这里的新增与修订内容。本地修改过的条目不会被覆盖，删除过的条目也不会被重复塞回。

共 **5** 条 · 数据源：[`curated.json`](curated.json) · [投稿你的 Prompt ↗](https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml) · 最近更新：`2026-12-11`

## 目录

| 标题 | 标签 | 变量占位符 | 简介 |
|---|---|---|---|
| [需求对齐](#align-goals) | `#编程` | — | 开干前先让 AI 用自己的话复述你的目标与问题，防止理解跑偏。 |
| [100x](#first-principles-100x) | `#编程` | `{{ability}}` | 从第一性原理出发，在不加资源、不降质量前提下寻找系统的 100 倍能力上限。 |
| [AI Agent 说明书瘦身](#prune-agent-docs) | `#编程` | — | 审计仓库内 AGENTS.md / skills / 规则文档，能转代码检查的转代码，并用盲测消融验证每段文字是否配得上上下文窗口。 |
| [优化产品动效](#polish-motion) | `#编程` | `{{model1}}` `{{model2}}` | 按「状态变化」全面审查产品动效，对齐苹果级克制、跟手、可打断与满帧体验。 |
| [优化用户体验](#polish-ux) | `#编程` | `{{model1}}` `{{model2}}` | 以「复杂留给系统，不要留给用户」为准则，系统性审查并修复产品交互与文案细节。 |

---

<a id="align-goals"></a>

## 需求对齐

开干前先让 AI 用自己的话复述你的目标与问题，防止理解跑偏。

> `#编程` · slug: `align-goals`

```text
restate in your own words what you think my goals are and what the problem i'm trying to solve is
```

<a id="first-principles-100x"></a>

## 100x

从第一性原理出发，在不加资源、不降质量前提下寻找系统的 100 倍能力上限。

> `#编程` · 变量：`{{ability}}` · slug: `first-principles-100x`

```text
我希望在不增加资源、不牺牲任何功能、正确性、稳定性和可维护性的前提下，把这个系统的{{ability}}能力提升100倍。
请从第一性原理出发，重新审视整个系统。允许质疑所有现有的架构、技术选型和实现方式，甚至可以思考某些工作本身是否还有存在的必要。
基于真实的代码和运行数据，寻找这个系统真正的性能极限。
先充分探索，给我一份有证据、有收益评估、有验证方法的方案，暂时不要修改代码。
```

<a id="prune-agent-docs"></a>

## AI Agent 说明书瘦身

审计仓库内 AGENTS.md / skills / 规则文档，能转代码检查的转代码，并用盲测消融验证每段文字是否配得上上下文窗口。

> `#编程` · slug: `prune-agent-docs`

```text
Audit all unstructured agent-facing text in this repo (AGENTS.md, skills, cursor rules, architecture/spec markdown docs) and replace as much of it as possible with executable code, types, lints, and tests. Then prove empirically what text actually earns its context window.

1. Inventory: list every doc, rule, and skill file, its byte size, and classify each claim into:
   - Restates code or types (delete)
   - Mechanically enforceable (convert into a linter, compiler check, typed API, or test, then delete the prose)
   - Irreducible judgment call (candidate to keep, only if concise)

2. Prune and enforce: move enforceable rules into CI/lints/tests first, delete the dead prose, and shrink root instructions to only what automated checks cannot catch.

3. Run a blinded ablation eval before keeping any remaining instructions/skills:
   - Pick 1 to 2 representative real tasks from this repo with an objective rubric and stress tests.
   - Pre-register a prune rule before running (for example: drop the larger text set unless its median beats the smaller set by at least 2 points).
   - Run 3 fresh isolated replicates per condition on clean commits that differ ONLY in the text under test:
     - A: full current instructions/skills
     - B: domain-only instructions
     - C: minimal root instructions only (0 skills/extra docs)
   - Audit transcripts for leaks (verify which files were actually opened vs just sitting in the system prompt).
   - Grade blinded diffs + built artifacts only (strip branch names, SHAs, and notes) using a separate judge model + automated probe tests.

4. Report the scorecard, which docs/skills were never opened, where extra text hurt or helped, and delete everything that fails the pre-registered prune rule. Turn any recurring failure modes into tests or lints, not new prose.
```

<a id="polish-motion"></a>

## 优化产品动效

按「状态变化」全面审查产品动效，对齐苹果级克制、跟手、可打断与满帧体验。

> `#编程` · 变量：`{{model1}}`、`{{model2}}` · slug: `polish-motion`

```text
把项目的动效整体做到苹果那种细腻、丝滑的水准。你自己审查整个项目，同时也让{{model1}}当整个的方案、文案、交互顾问，审完直接做。
怎么找：不要按部件去列，按"状态变化"去找。界面上任何东西的状态一变——出现、消失、移动、变大小、换内容、换图标、数值跳动、按下、悬停、加载、完成、出错——都问一句：这个变化用户看得懂吗？是突然跳过去的，还是有来有去、交代清楚了？顺着这个思路，大到页面切换，小到一个图标、一个数字、一个勾，都在范围里。
好动效的标准：
- 动效是在解释发生了什么：东西从哪来、到哪去、和什么有关，而不是装饰。
- 整个项目一套语言：同一类变化用同一种曲线和节奏，项目里已有的统一下来，不要每处自己发明。
- 克制：快、轻、不抢戏；用户反复做的操作要更快，宁可少动也不乱动。
- 跟手、可打断：拖动和调整大小时直接跟手，动画进行中再次操作也能自然接上。
- 不付性能代价：只动必要的东西，长内容里也要稳定满帧，自己量过再交付。
- 不引入新问题：不抖、不闪、不重排、不溢出，尊重系统的"减少动态效果"。
- 手机、窄窗口、宽屏、深浅色都要成立。
做完以后让{{model2}}进行一下审查
```

<a id="polish-ux"></a>

## 优化用户体验

以「复杂留给系统，不要留给用户」为准则，系统性审查并修复产品交互与文案细节。

> `#编程` · 变量：`{{model1}}`、`{{model2}}` · slug: `polish-ux`

```text
复杂应该留给我们系统，不要留给用户，用户体验至高无上。
按这条原则审查我们整个项目，同时也让{{model1}}当整个的方案、文案、交互顾问，重点看：
- 系统能判断的，不留给用户
- 此刻没用的，就不出现
- 能替人做的，就直接做
- 同一件事，处处一样
- 按下去有回应，再按能收回
- 不打断人手上的事
- 常用的好做，会丢东西的难误碰
- 界面自己说明自己
然后直接修好，修完亲手用一遍确认，再用{{model2}}帮忙做一下审查。
```

---

## 贡献你的 Prompt

如果你也有压箱底、日常反复在用的好 Prompt，非常欢迎分享进来，让所有 Cue 用户在不升级 App 的情况下直接拉取使用：

**收录偏好（宁缺毋滥）**：
- **真实高频自用**：你自己反复使用且显著改善过 AI 输出质量，而不是泛泛的「扮演资深专家」模板。
- **高信噪比**：包含清晰判断标准、约束条件或可执行步骤；动态部分善用 `{{变量名}}` 占位符。
- **可直接复用**：已去掉个人或项目私密信息，换个项目也能拿来就用。

**两种投稿方式**：
1. **零门槛表单投稿（推荐）**：直接填写 [Submit a Prompt Issue 表单](https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml)。
2. **直接提 PR**：在 [`prompts/curated.json`](curated.json) 的 `prompts` 数组里追加一条记录并提 PR（无需本地构建 macOS App，合入 `main` 后会自动重新生成本页）：

```json
{
  "slug": "your-prompt-slug",
  "title": "你的 Prompt 标题",
  "summary": "一句话说明解决什么问题。",
  "author": "@your-github-handle",
  "tags": ["编程"],
  "content": "完整 Prompt 正文，可使用 {{变量}} 占位符。"
}
```

> 署名说明：填了 `author` 后，合并进主库时会在本页与 Cue 客户端的出处栏显示你的署名（例如 `精选 · @your-github-handle`）。

## 维护说明

- 本目录唯一数据源为 [`prompts/curated.json`](curated.json)。
- 校验格式：`python3 scripts/render-prompts-readme.py --validate`；本地重新生成本页：`python3 scripts/render-prompts-readme.py`。
