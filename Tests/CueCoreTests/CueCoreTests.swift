import Foundation
import Testing
@testable import CueCore

@Suite("CueCore Tests")
struct CueCoreTests {
    @Test("Extract and render {{variable}} placeholders")
    func extractAndRenderVariables() {
        let template = "以 {{角色}} 视角审视 {{产品}}，并给 {{角色}} 一条可执行建议。"
        let vars = PromptEngine.extractVariables(from: template)
        #expect(vars == ["角色", "产品"])

        let rendered = PromptEngine.render(content: template, values: [
            "角色": "产品总监",
            "产品": "Cue"
        ])
        #expect(rendered == "以 产品总监 视角审视 Cue，并给 产品总监 一条可执行建议。")

        let partial = PromptEngine.render(content: template, values: ["角色": "设计师", "产品": ""])
        #expect(partial == "以 设计师 视角审视 {{产品}}，并给 设计师 一条可执行建议。")
    }

    @Test("Split prompt content into text and variable segments")
    func promptSegments() {
        let segs = PromptEngine.segments(from: "翻译成 {{语言}}：{{内容}}")
        #expect(segs == [
            .text("翻译成 "),
            .variable("语言"),
            .text("："),
            .variable("内容")
        ])
    }

    @Test("Infer clean short titles from captured text")
    func inferTitleStripsMarkdownAndTruncates() {
        let t1 = PromptEngine.inferTitle(from: "\n# 「毒舌产品总监」\n具体正文")
        #expect(t1 == "毒舌产品总监")

        let t2 = PromptEngine.inferTitle(from: "这是一段非常非常非常非常非常非常非常长的一句话用于测试标题截断")
        #expect(t2.hasSuffix("…"))
        #expect(t2.count <= 25)

        let t3 = PromptEngine.inferTitle(from: "   ", sourceTitle: "X Post")
        #expect(t3 == "X Post")
    }

    @Test("Search ranking prioritizes title match and pinned prompts")
    func searchAndRanking() {
        let a = PromptItem(title: "代码审稿", content: "审查竞态条件", tags: ["编程"], isPinned: false)
        let b = PromptItem(title: "日常润色", content: "适合产品和代码文档", tags: ["写作"], isPinned: true)
        let c = PromptItem(title: "置顶产品拆解", content: "拆解漏洞", tags: ["产品"], isPinned: true)

        let all = PromptEngine.filter(prompts: [a, b, c], query: "", selectedTag: nil)
        #expect(all[0].isPinned)
        #expect(all[1].isPinned)
        #expect(!all[2].isPinned)

        let codeResults = PromptEngine.filter(prompts: [a, b, c], query: "代码", selectedTag: nil)
        #expect(codeResults.count == 2)
        #expect(codeResults.first?.id == a.id)

        let tagFiltered = PromptEngine.filter(prompts: [a, b, c], query: "", selectedTag: "产品")
        #expect(tagFiltered.map(\.id) == [c.id])
    }

    @Test("Normalize and deduplicate tags")
    func tagNormalizationAndParsing() {
        let parsed = PromptItem.parseTagString("#写作, 编程，产品 写作 #AI")
        #expect(parsed == ["写作", "编程", "产品", "AI"])
    }

    @Test("Atomic JSON storage round-trip and Markdown export")
    func atomicStorageRoundTripAndMarkdownExport() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("cue-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let storage = PromptStorage(baseDirectory: tmpDir)
        let sample = [
            PromptItem(
                title: "测试提示词",
                content: "分析 {{主题}}",
                tags: ["测试"],
                sourceURL: "https://x.com/test",
                sourceApp: "Safari",
                isPinned: true
            )
        ]

        try storage.savePrompts(sample)
        let loaded = try storage.loadPrompts()
        #expect(loaded.count == 1)
        #expect(loaded[0].title == "测试提示词")
        #expect(loaded[0].sourceDomain == "x.com")

        let md = storage.exportMarkdown(prompts: loaded)
        #expect(md.contains("## 测试提示词"))
        #expect(md.contains("分析 {{主题}}"))
        #expect(md.contains("https://x.com/test"))
    }
}
