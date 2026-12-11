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

    @Test("SemVer parsing, ordering, and stable update eligibility")
    func semVerAndUpdateEligibility() {
        #expect(SemVer(parsing: "v0.1.1")! < SemVer(parsing: "v0.2.0")!)
        #expect(SemVer(parsing: "0.2.0-beta.1")! < SemVer(parsing: "0.2.0")!)
        #expect(UpdateEngine.shouldOfferUpdate(currentVersion: "0.1.1", latestTag: "v0.2.0"))
        #expect(!UpdateEngine.shouldOfferUpdate(currentVersion: "0.2.0", latestTag: "v0.2.0"))
        #expect(!UpdateEngine.shouldOfferUpdate(currentVersion: "0.3.0", latestTag: "v0.2.0"))
        #expect(!UpdateEngine.shouldOfferUpdate(currentVersion: "0.1.1", latestTag: "v0.2.0-rc.1"))
    }

    @Test("Parse GitHub latest release redirect and SHA256SUMS")
    func parseRedirectAndChecksums() {
        let tag = UpdateEngine.parseLatestTag(fromRedirectLocation: "https://github.com/mzopedia/Cue/releases/tag/v0.2.0")
        #expect(tag == "v0.2.0")

        let assets = UpdateEngine.releaseAssets(forTag: "v0.2.0")
        #expect(assets?.zipFilename == "Cue-v0.2.0-macOS-arm64.zip")
        #expect(assets?.zipURL.absoluteString == "https://github.com/mzopedia/Cue/releases/download/v0.2.0/Cue-v0.2.0-macOS-arm64.zip")

        let sums = """
        b15fde451efca53f03c3e822f0a1d63e46ad0606808e97177b99aaa599b7bd11  Cue-v0.2.0-macOS-arm64.dmg
        6e7f7377402f4872b4f7d3ba4084c5e04c1bc8405879dbe24ec9f2e705f09da0  Cue-v0.2.0-macOS-arm64.zip
        """
        let expected = UpdateEngine.parseExpectedSHA256(fromSumsText: sums, filename: "Cue-v0.2.0-macOS-arm64.zip")
        #expect(expected == "6e7f7377402f4872b4f7d3ba4084c5e04c1bc8405879dbe24ec9f2e705f09da0")
        #expect(UpdateEngine.parseExpectedSHA256(fromSumsText: sums, filename: "missing.zip") == nil)
    }

    @Test("CueSettings backwards-compatible decoding defaults both independent update flags to true")
    func settingsBackwardsCompat() throws {
        let legacyJSON = """
        {
          "autoPasteOnSelect": true,
          "captureBrowserSource": true,
          "promptVariablesBeforePaste": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(CueSettings.self, from: legacyJSON)
        #expect(decoded.autoCheckUpdates == true)
        #expect(decoded.autoCheckCuratedPrompts == true)
        #expect(decoded.promptVariablesBeforePaste == false)
    }

    @Test("Repo prompts/curated.json decodes cleanly with valid author prompts")
    func repoCuratedCatalogValidates() throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repoRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let catalogURL = repoRoot.appendingPathComponent("prompts/curated.json")
        let data = try Data(contentsOf: catalogURL)
        let catalog = try CuratedPromptEngine.decodeCatalog(from: data)

        #expect(catalog.prompts.count >= 5)
        let slugs = catalog.prompts.map(\.slug)
        #expect(Set(slugs).count == slugs.count)
        #expect(slugs.contains("align-goals"))
        #expect(slugs.contains("first-principles-100x"))
        #expect(slugs.contains("prune-agent-docs"))
        #expect(slugs.contains("polish-motion"))
        #expect(slugs.contains("polish-ux"))

        let hundredX = try #require(catalog.prompts.first(where: { $0.slug == "first-principles-100x" }))
        #expect(PromptEngine.extractVariables(from: hundredX.content) == ["ability"])

        let motion = try #require(catalog.prompts.first(where: { $0.slug == "polish-motion" }))
        #expect(PromptEngine.extractVariables(from: motion.content) == ["model1", "model2"])
    }

    @Test("Starter prompts load from author curated catalog with metadata")
    func starterPromptsUseCuratedCatalog() {
        let starters = PromptItem.starterPrompts()
        #expect(starters.count == CuratedPromptEngine.fallbackCatalog.prompts.count)
        #expect(starters.allSatisfy { $0.isCurated })
        #expect(starters.allSatisfy { $0.displaySource == CuratedPromptEngine.defaultSourceTitle })
        #expect(starters.first?.title == "需求对齐")
    }

    @Test("Curated merge adds new prompts, updates unmodified ones, protects local edits, and respects deletions")
    func curatedMergeLifecycle() {
        let v1 = CuratedPromptCatalog(
            author: "mzopedia",
            updatedAt: "2026-12-11",
            prompts: [
                CuratedPromptEntry(slug: "a", title: "Prompt A", content: "Content A v1", tags: ["编程"]),
                CuratedPromptEntry(slug: "b", title: "Prompt B", content: "Content B v1", tags: ["编程"]),
                CuratedPromptEntry(slug: "c", title: "Prompt C", content: "Content C v1", tags: ["编程"])
            ]
        )

        // 1. Initial sync into empty library
        let first = CuratedPromptEngine.merge(catalog: v1, into: [], syncState: CuratedSyncState())
        #expect(first.addedCount == 3)
        #expect(first.updatedCount == 0)
        #expect(first.prompts.count == 3)

        // Simulate user usage on A, local edit on B, and deleting C
        var localPrompts = first.prompts
        var syncState = first.syncState

        let idxA = localPrompts.firstIndex(where: { $0.curatedSlug == "a" })!
        let originalIDA = localPrompts[idxA].id
        localPrompts[idxA].usageCount = 7
        localPrompts[idxA].isPinned = true

        let idxB = localPrompts.firstIndex(where: { $0.curatedSlug == "b" })!
        localPrompts[idxB].content = "My customized B content"

        localPrompts.removeAll { $0.curatedSlug == "c" }
        syncState.markDismissed("c")

        // 2. Upstream updates A, B, C and adds D (completely independent of app version)
        let v2 = CuratedPromptCatalog(
            author: "mzopedia",
            updatedAt: "2026-12-12",
            prompts: [
                CuratedPromptEntry(slug: "a", title: "Prompt A", content: "Content A v2", tags: ["编程", "架构"]),
                CuratedPromptEntry(slug: "b", title: "Prompt B", content: "Content B v2", tags: ["编程"]),
                CuratedPromptEntry(slug: "c", title: "Prompt C", content: "Content C v2", tags: ["编程"]),
                CuratedPromptEntry(slug: "d", title: "Prompt D", content: "Content D v1", tags: ["产品"])
            ]
        )

        let second = CuratedPromptEngine.merge(catalog: v2, into: localPrompts, syncState: syncState)
        #expect(second.addedCount == 1)
        #expect(second.updatedCount == 1)
        #expect(second.skippedCustomizedCount == 1)
        #expect(second.skippedDismissedCount == 1)
        #expect(second.prompts.count == 3) // A (updated), B (customized), D (added); C stays deleted

        let updatedA = second.prompts.first(where: { $0.curatedSlug == "a" })!
        #expect(updatedA.id == originalIDA)
        #expect(updatedA.usageCount == 7)
        #expect(updatedA.isPinned == true)
        #expect(updatedA.content == "Content A v2")
        #expect(updatedA.tags == ["编程", "架构"])

        let preservedB = second.prompts.first(where: { $0.curatedSlug == "b" })!
        #expect(preservedB.content == "My customized B content")
        #expect(second.prompts.contains(where: { $0.curatedSlug == "c" }) == false)
        #expect(second.prompts.contains(where: { $0.curatedSlug == "d" }) == true)

        // 3. Explicit restore of dismissed prompts brings C back without duplicating A/B/D
        let restored = CuratedPromptEngine.merge(
            catalog: v2,
            into: second.prompts,
            syncState: second.syncState,
            includeDismissed: true
        )
        #expect(restored.addedCount == 1)
        #expect(restored.prompts.contains(where: { $0.curatedSlug == "c" }))
        #expect(restored.syncState.dismissedSlugs.isEmpty)
    }

    @Test("Curated merge adopts pre-existing unlinked local prompts with matching content without duplicating")
    func curatedMergeAdoptsExistingUnlinkedPrompts() {
        let existingLocal = [
            PromptItem(
                title: "需求对齐",
                content: "restate in your own words what you think my goals are and what the problem i'm trying to solve is",
                tags: ["编程"],
                usageCount: 5
            )
        ]
        let originalID = existingLocal[0].id

        let merged = CuratedPromptEngine.merge(
            catalog: CuratedPromptEngine.fallbackCatalog,
            into: existingLocal,
            syncState: CuratedSyncState()
        )

        #expect(merged.linkedCount == 1)
        #expect(merged.addedCount == CuratedPromptEngine.fallbackCatalog.prompts.count - 1)
        #expect(merged.prompts.count == CuratedPromptEngine.fallbackCatalog.prompts.count)

        let adopted = merged.prompts.first(where: { $0.id == originalID })!
        #expect(adopted.curatedSlug == "align-goals")
        #expect(adopted.usageCount == 5)
        #expect(adopted.displaySource == CuratedPromptEngine.defaultSourceTitle)
    }

    @Test("PromptStorage persists curated-sync.json and decodes legacy prompts without curated fields")
    func storageCuratedSyncAndLegacyDecode() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("cue-curated-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let storage = PromptStorage(baseDirectory: tmpDir)
        try storage.ensureDirectoryExists()

        // Legacy prompts.json without curatedSlug/curatedContentHash
        let legacyJSON = """
        {
          "prompts": [
            {
              "content": "legacy body",
              "createdAt": "2026-12-10T08:00:00Z",
              "id": "BD0D4921-74DD-448E-8B71-62539F18263B",
              "isPinned": false,
              "tags": ["编程"],
              "title": "旧数据",
              "updatedAt": "2026-12-10T08:00:00Z",
              "usageCount": 2
            }
          ],
          "schemaVersion": 1,
          "updatedAt": "2026-12-10T08:00:00Z"
        }
        """.data(using: .utf8)!
        try legacyJSON.write(to: storage.promptsURL)

        let loaded = try storage.loadPrompts()
        #expect(loaded.count == 1)
        #expect(loaded[0].curatedSlug == nil)
        #expect(loaded[0].usageCount == 2)

        var syncState = CuratedSyncState(
            lastSyncedAt: Date(timeIntervalSince1970: 1_765_400_000),
            catalogUpdatedAt: "2026-12-11",
            etag: "\"abc123\"",
            dismissedSlugs: ["polish-ux"],
            knownSlugs: ["align-goals", "polish-ux"]
        )
        syncState.markDismissed("100x")
        try storage.saveCuratedSyncState(syncState)

        let reloadedSync = storage.loadCuratedSyncState()
        #expect(reloadedSync.etag == "\"abc123\"")
        #expect(reloadedSync.dismissedSlugs == ["100x", "polish-ux"])
        #expect(reloadedSync.catalogUpdatedAt == "2026-12-11")
    }

    @Test("Contributor attribution formats community handles cleanly while keeping author default")
    func curatedContributorAttribution() {
        let authorEntry = CuratedPromptEntry(slug: "mine", title: "Own", content: "Body", author: "mzopedia")
        let handleEntry = CuratedPromptEntry(slug: "comm-1", title: "Comm", content: "Body", author: "alice")
        let atHandleEntry = CuratedPromptEntry(slug: "comm-2", title: "Comm2", content: "Body", author: "@bob-dev")
        let displayEntry = CuratedPromptEntry(slug: "comm-3", title: "Comm3", content: "Body", author: "张三")

        #expect(CuratedPromptEngine.resolvedSourceTitle(for: authorEntry, catalogAuthor: "mzopedia") == "作者精选")
        #expect(CuratedPromptEngine.resolvedSourceTitle(for: handleEntry, catalogAuthor: "mzopedia") == "精选 · @alice")
        #expect(CuratedPromptEngine.resolvedSourceTitle(for: atHandleEntry, catalogAuthor: "mzopedia") == "精选 · @bob-dev")
        #expect(CuratedPromptEngine.resolvedSourceTitle(for: displayEntry, catalogAuthor: "mzopedia") == "精选 · 张三")

        let item = CuratedPromptEngine.makePromptItem(from: handleEntry, author: "mzopedia")
        #expect(item.displaySource == "精选 · @alice")
        #expect(CuratedPromptEngine.submitPromptURL().absoluteString == "https://github.com/mzopedia/Cue/issues/new?template=submit_prompt.yml")
    }
}
