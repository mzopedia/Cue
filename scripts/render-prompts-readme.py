#!/usr/bin/env python3
"""Render and validate prompts/README.md from prompts/curated.json (single source of truth)."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG_PATH = ROOT / "prompts" / "curated.json"
README_PATH = ROOT / "prompts" / "README.md"
REPO_SLUG = "mzopedia/Cue"

VAR_RE = re.compile(r"\{\{\s*([^{}\n]+?)\s*\}\}")
GITHUB_HANDLE_RE = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$")


def extract_variables(content: str) -> list[str]:
    seen: set[str] = set()
    result: list[str] = []
    for match in VAR_RE.finditer(content):
        name = match.group(1).strip()
        if name and name not in seen:
            seen.add(name)
            result.append(name)
    return result


def fence_for(content: str) -> str:
    longest = 0
    for m in re.finditer(r"`+", content):
        longest = max(longest, len(m.group(0)))
    return "`" * max(3, longest + 1)


def escape_table_cell(text: str) -> str:
    return text.replace("|", "\\|").replace("\n", " ").strip()


def format_contributor(raw_author: str, catalog_author: str) -> str | None:
    cleaned = raw_author.strip()
    if not cleaned:
        return None
    normalized_entry = cleaned.lstrip("@")
    normalized_catalog = catalog_author.strip().lstrip("@")
    if not normalized_entry or normalized_entry.lower() == normalized_catalog.lower():
        return None
    if GITHUB_HANDLE_RE.match(normalized_entry):
        return f"[@{normalized_entry}](https://github.com/{normalized_entry})"
    return cleaned


def render_markdown(catalog: dict) -> str:
    author = str(catalog.get("author") or "mzopedia").strip()
    updated_at = str(catalog.get("updatedAt") or "").strip()
    prompts = catalog.get("prompts")
    if not isinstance(prompts, list) or not prompts:
        raise ValueError("prompts/curated.json must contain a non-empty 'prompts' array")

    submit_issue_url = f"https://github.com/{REPO_SLUG}/issues/new?template=submit_prompt.yml"

    lines: list[str] = [
        "<!-- This file is auto-generated from prompts/curated.json. Edit curated.json instead. -->",
        "",
        f"# Cue 精选 Prompt 库（by {author} & 社区贡献者）",
        "",
        "这里是 Cue 作者日常实战收集与打磨的个人 Prompt 集（也欢迎你投稿自己高频自用的好 Prompt），既可以直接在这里浏览复制，也会作为 Cue 新安装时的默认精选库。",
        "",
        f"> **独立于 App 版本更新**：在 Cue 中，你无需升级应用，随时可以通过菜单栏「**同步作者精选 Prompt…**」或「**设置 → 作者精选 Prompt → 拉取最新 Prompt**」直接从 Git `main` 分支拉取这里的新增与修订内容。本地修改过的条目不会被覆盖，删除过的条目也不会被重复塞回。",
        "",
    ]

    meta_parts = [
        f"共 **{len(prompts)}** 条",
        "数据源：[`curated.json`](curated.json)",
        f"[投稿你的 Prompt ↗]({submit_issue_url})",
    ]
    if updated_at:
        meta_parts.append(f"最近更新：`{updated_at}`")
    lines.append(" · ".join(meta_parts))
    lines.append("")

    # Table of contents
    lines.append("## 目录")
    lines.append("")
    lines.append("| 标题 | 标签 | 变量占位符 | 简介 |")
    lines.append("|---|---|---|---|")

    seen_slugs: set[str] = set()
    for idx, entry in enumerate(prompts, start=1):
        if not isinstance(entry, dict):
            raise ValueError(f"Prompt #{idx} must be a JSON object")
        slug = str(entry.get("slug") or "").strip()
        title = str(entry.get("title") or "").strip()
        content = str(entry.get("content") or "").strip()
        summary = str(entry.get("summary") or "").strip()
        tags = [str(t).strip().lstrip("#") for t in (entry.get("tags") or []) if str(t).strip()]

        if not slug:
            raise ValueError(f"Prompt #{idx} is missing a non-empty 'slug'")
        if slug.lower() in seen_slugs:
            raise ValueError(f"Duplicate slug in curated.json: {slug}")
        seen_slugs.add(slug.lower())
        if not title or not content:
            raise ValueError(f"Prompt '{slug}' must have non-empty 'title' and 'content'")

        variables = extract_variables(content)
        tags_cell = " ".join(f"`#{t}`" for t in tags) if tags else "—"
        vars_cell = " ".join(f"`{{{{{v}}}}}`" for v in variables) if variables else "—"
        summary_cell = escape_table_cell(summary) if summary else "—"
        lines.append(f"| [{escape_table_cell(title)}](#{slug}) | {tags_cell} | {vars_cell} | {summary_cell} |")

    lines.append("")
    lines.append("---")
    lines.append("")

    # Full prompt cards
    for entry in prompts:
        slug = str(entry["slug"]).strip()
        title = str(entry["title"]).strip()
        content = str(entry["content"]).strip()
        summary = str(entry.get("summary") or "").strip()
        tags = [str(t).strip().lstrip("#") for t in (entry.get("tags") or []) if str(t).strip()]
        contributor = format_contributor(str(entry.get("author") or ""), author)
        variables = extract_variables(content)

        lines.append(f'<a id="{slug}"></a>')
        lines.append("")
        lines.append(f"## {title}")
        lines.append("")

        if summary:
            lines.append(summary)
            lines.append("")

        meta: list[str] = []
        if tags:
            meta.append(" ".join(f"`#{t}`" for t in tags))
        if variables:
            meta.append("变量：" + "、".join(f"`{{{{{v}}}}}`" for v in variables))
        if contributor:
            meta.append(f"贡献者：{contributor}")
        meta.append(f"slug: `{slug}`")
        lines.append("> " + " · ".join(meta))
        lines.append("")

        fence = fence_for(content)
        lines.append(f"{fence}text")
        lines.append(content)
        lines.append(fence)
        lines.append("")

    lines.append("---")
    lines.append("")
    lines.append("## 贡献你的 Prompt")
    lines.append("")
    lines.append("如果你也有压箱底、日常反复在用的好 Prompt，非常欢迎分享进来，让所有 Cue 用户在不升级 App 的情况下直接拉取使用：")
    lines.append("")
    lines.append("**收录偏好（宁缺毋滥）**：")
    lines.append("- **真实高频自用**：你自己反复使用且显著改善过 AI 输出质量，而不是泛泛的「扮演资深专家」模板。")
    lines.append("- **高信噪比**：包含清晰判断标准、约束条件或可执行步骤；动态部分善用 `{{变量名}}` 占位符。")
    lines.append("- **可直接复用**：已去掉个人或项目私密信息，换个项目也能拿来就用。")
    lines.append("")
    lines.append("**两种投稿方式**：")
    lines.append(f"1. **零门槛表单投稿（推荐）**：直接填写 [Submit a Prompt Issue 表单]({submit_issue_url})。")
    lines.append("2. **直接提 PR**：在 [`prompts/curated.json`](curated.json) 的 `prompts` 数组里追加一条记录并提 PR（无需本地构建 macOS App，合入 `main` 后会自动重新生成本页）：")
    lines.append("")
    lines.append("```json")
    lines.append("{")
    lines.append('  "slug": "your-prompt-slug",')
    lines.append('  "title": "你的 Prompt 标题",')
    lines.append('  "summary": "一句话说明解决什么问题。",')
    lines.append('  "author": "@your-github-handle",')
    lines.append('  "tags": ["编程"],')
    lines.append('  "content": "完整 Prompt 正文，可使用 {{变量}} 占位符。"')
    lines.append("}")
    lines.append("```")
    lines.append("")
    lines.append("> 署名说明：填了 `author` 后，合并进主库时会在本页与 Cue 客户端的出处栏显示你的署名（例如 `精选 · @your-github-handle`）。")
    lines.append("")
    lines.append("## 维护说明")
    lines.append("")
    lines.append("- 本目录唯一数据源为 [`prompts/curated.json`](curated.json)。")
    lines.append("- 校验格式：`python3 scripts/render-prompts-readme.py --validate`；本地重新生成本页：`python3 scripts/render-prompts-readme.py`。")
    lines.append("")

    return "\n".join(lines)


def main() -> int:
    args = set(sys.argv[1:])
    check_only = "--check" in args
    validate_only = "--validate" in args

    with CATALOG_PATH.open("r", encoding="utf-8") as f:
        catalog = json.load(f)

    rendered = render_markdown(catalog)

    if validate_only:
        print(f"Validated {CATALOG_PATH.relative_to(ROOT)} ({len(catalog['prompts'])} prompts).")
        return 0

    if check_only:
        existing = README_PATH.read_text(encoding="utf-8") if README_PATH.exists() else ""
        if existing != rendered:
            print("prompts/README.md is out of sync with prompts/curated.json", file=sys.stderr)
            return 1
        print("prompts/README.md is up to date.")
        return 0

    README_PATH.write_text(rendered, encoding="utf-8")
    print(f"Rendered {README_PATH.relative_to(ROOT)} ({len(catalog['prompts'])} prompts).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
