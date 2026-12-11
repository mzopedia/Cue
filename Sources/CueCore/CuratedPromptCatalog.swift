import CryptoKit
import Foundation

public struct CuratedPromptEntry: Codable, Equatable, Hashable, Sendable {
    public var slug: String
    public var title: String
    public var content: String
    public var tags: [String]
    public var summary: String?
    public var author: String?
    public var sourceTitle: String?
    public var sourceURL: String?
    public var isPinned: Bool

    public init(
        slug: String,
        title: String,
        content: String,
        tags: [String] = [],
        summary: String? = nil,
        author: String? = nil,
        sourceTitle: String? = nil,
        sourceURL: String? = nil,
        isPinned: Bool = false
    ) {
        self.slug = Self.normalizeSlug(slug, fallbackTitle: title)
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.content = content.trimmingCharacters(in: .whitespacesAndNewlines)
        self.tags = PromptItem.normalizeTags(tags)
        self.summary = summary?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.author = author?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.sourceTitle = sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.sourceURL = sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.isPinned = isPinned
    }

    enum CodingKeys: String, CodingKey {
        case slug
        case title
        case content
        case tags
        case summary
        case author
        case sourceTitle
        case sourceURL
        case isPinned
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawTitle = try c.decode(String.self, forKey: .title)
        let rawContent = try c.decode(String.self, forKey: .content)
        let rawSlug = try c.decodeIfPresent(String.self, forKey: .slug) ?? ""
        let rawTags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        let rawSummary = try c.decodeIfPresent(String.self, forKey: .summary)
        let rawAuthor = try c.decodeIfPresent(String.self, forKey: .author)
        let rawSourceTitle = try c.decodeIfPresent(String.self, forKey: .sourceTitle)
        let rawSourceURL = try c.decodeIfPresent(String.self, forKey: .sourceURL)
        let rawPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false

        self.init(
            slug: rawSlug,
            title: rawTitle,
            content: rawContent,
            tags: rawTags,
            summary: rawSummary,
            author: rawAuthor,
            sourceTitle: rawSourceTitle,
            sourceURL: rawSourceURL,
            isPinned: rawPinned
        )
    }

    public static func normalizeSlug(_ raw: String, fallbackTitle: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        let cleaned = fallbackTitle
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: #"\s+"#, with: "-", options: .regularExpression)
        if !cleaned.isEmpty {
            return cleaned
        }
        return "prompt"
    }
}

public struct CuratedPromptCatalog: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var author: String
    public var updatedAt: String?
    public var prompts: [CuratedPromptEntry]

    public init(
        schemaVersion: Int = 1,
        author: String = "mzopedia",
        updatedAt: String? = nil,
        prompts: [CuratedPromptEntry]
    ) {
        self.schemaVersion = schemaVersion
        self.author = author.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty ?? "mzopedia"
        self.updatedAt = updatedAt?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.prompts = prompts
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case author
        case updatedAt
        case prompts
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let version = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        let author = try c.decodeIfPresent(String.self, forKey: .author) ?? "mzopedia"
        let updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt)
        let prompts = try c.decode([CuratedPromptEntry].self, forKey: .prompts)
        self.init(schemaVersion: version, author: author, updatedAt: updatedAt, prompts: prompts)
    }
}

public struct CuratedSyncState: Codable, Equatable, Sendable {
    public var lastSyncedAt: Date?
    public var catalogUpdatedAt: String?
    public var etag: String?
    public var dismissedSlugs: [String]
    public var knownSlugs: [String]

    public init(
        lastSyncedAt: Date? = nil,
        catalogUpdatedAt: String? = nil,
        etag: String? = nil,
        dismissedSlugs: [String] = [],
        knownSlugs: [String] = []
    ) {
        self.lastSyncedAt = lastSyncedAt
        self.catalogUpdatedAt = catalogUpdatedAt
        self.etag = etag
        self.dismissedSlugs = Self.normalizeSlugs(dismissedSlugs)
        self.knownSlugs = Self.normalizeSlugs(knownSlugs)
    }

    enum CodingKeys: String, CodingKey {
        case lastSyncedAt
        case catalogUpdatedAt
        case etag
        case dismissedSlugs
        case knownSlugs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.lastSyncedAt = try c.decodeIfPresent(Date.self, forKey: .lastSyncedAt)
        self.catalogUpdatedAt = try c.decodeIfPresent(String.self, forKey: .catalogUpdatedAt)
        self.etag = try c.decodeIfPresent(String.self, forKey: .etag)
        self.dismissedSlugs = Self.normalizeSlugs(try c.decodeIfPresent([String].self, forKey: .dismissedSlugs) ?? [])
        self.knownSlugs = Self.normalizeSlugs(try c.decodeIfPresent([String].self, forKey: .knownSlugs) ?? [])
    }

    public mutating func markDismissed(_ slug: String) {
        let key = slug.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return }
        if !dismissedSlugs.contains(where: { $0.lowercased() == key }) {
            dismissedSlugs.append(key)
            dismissedSlugs.sort()
        }
    }

    public static func normalizeSlugs(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in raw {
            let key = item.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !key.isEmpty else { continue }
            if seen.insert(key).inserted {
                result.append(key)
            }
        }
        return result.sorted()
    }
}

public struct CuratedMergeResult: Equatable, Sendable {
    public let prompts: [PromptItem]
    public let syncState: CuratedSyncState
    public let addedCount: Int
    public let updatedCount: Int
    public let linkedCount: Int
    public let unchangedCount: Int
    public let skippedCustomizedCount: Int
    public let skippedDismissedCount: Int

    public var changedCount: Int {
        addedCount + updatedCount
    }

    public var hasVisibleChanges: Bool {
        addedCount > 0 || updatedCount > 0
    }

    public var hasStorageChanges: Bool {
        addedCount > 0 || updatedCount > 0 || linkedCount > 0
    }
}

public enum CuratedCatalogError: LocalizedError, Equatable, Sendable {
    case emptyCatalog

    public var errorDescription: String? {
        switch self {
        case .emptyCatalog:
            return "作者精选列表中没有有效的 Prompt 条目"
        }
    }
}

public enum CuratedPromptEngine {
    public static let defaultBranch = "main"
    public static let defaultCatalogPath = "prompts/curated.json"
    public static let defaultReadmePath = "prompts/README.md"
    public static let defaultSourceTitle = "作者精选"

    public static func rawCatalogURL(
        repo: String = UpdateEngine.defaultRepo,
        branch: String = defaultBranch
    ) -> URL {
        URL(string: "https://raw.githubusercontent.com/\(repo)/\(branch)/\(defaultCatalogPath)")!
    }

    public static func readmePageURL(
        repo: String = UpdateEngine.defaultRepo,
        branch: String = defaultBranch
    ) -> URL {
        URL(string: "https://github.com/\(repo)/blob/\(branch)/\(defaultReadmePath)")!
    }

    public static func submitPromptURL(
        repo: String = UpdateEngine.defaultRepo
    ) -> URL {
        URL(string: "https://github.com/\(repo)/issues/new?template=submit_prompt.yml")!
    }

    public static func resolvedSourceTitle(
        for entry: CuratedPromptEntry,
        catalogAuthor: String
    ) -> String {
        if let explicit = entry.sourceTitle, !explicit.isEmpty {
            return explicit
        }
        if let rawAuthor = entry.author?.trimmingCharacters(in: .whitespacesAndNewlines), !rawAuthor.isEmpty {
            let normalizedEntry = rawAuthor.trimmingCharacters(in: CharacterSet(charactersIn: "@"))
            let normalizedCatalog = catalogAuthor
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "@"))
            if !normalizedEntry.isEmpty && normalizedEntry.caseInsensitiveCompare(normalizedCatalog) != .orderedSame {
                let isHandle = normalizedEntry.unicodeScalars.allSatisfy {
                    ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "-" || $0 == "_"
                }
                let displayAuthor = isHandle ? "@\(normalizedEntry)" : rawAuthor
                return "精选 · \(displayAuthor)"
            }
        }
        return defaultSourceTitle
    }

    public static func entrySourceURL(
        slug: String,
        repo: String = UpdateEngine.defaultRepo,
        branch: String = defaultBranch
    ) -> String {
        let encodedSlug = slug.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? slug
        return "https://github.com/\(repo)/blob/\(branch)/\(defaultReadmePath)#\(encodedSlug)"
    }

    public static func decodeCatalog(from data: Data) throws -> CuratedPromptCatalog {
        let decoded = try JSONDecoder().decode(CuratedPromptCatalog.self, from: data)
        var seen = Set<String>()
        var valid: [CuratedPromptEntry] = []

        for entry in decoded.prompts {
            guard !entry.title.isEmpty, !entry.content.isEmpty else { continue }
            let key = entry.slug.lowercased()
            if seen.insert(key).inserted {
                valid.append(entry)
            }
        }

        guard !valid.isEmpty else {
            throw CuratedCatalogError.emptyCatalog
        }

        return CuratedPromptCatalog(
            schemaVersion: decoded.schemaVersion,
            author: decoded.author,
            updatedAt: decoded.updatedAt,
            prompts: valid
        )
    }

    /// Stable SHA-256 fingerprint of a curated entry's canonical title, content, and tags.
    public static func contentHash(title: String, content: String, tags: [String]) -> String {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedContent = normalizedContentKey(content)
        let normalizedTags = PromptItem.normalizeTags(tags).joined(separator: "\u{1}")
        let payload = "\(normalizedTitle)\u{0}\(normalizedContent)\u{0}\(normalizedTags)"
        let digest = SHA256.hash(data: Data(payload.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func normalizedContentKey(_ content: String) -> String {
        content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func makePromptItem(
        from entry: CuratedPromptEntry,
        author: String,
        createdAt: Date = Date(),
        repo: String = UpdateEngine.defaultRepo
    ) -> PromptItem {
        let hash = contentHash(title: entry.title, content: entry.content, tags: entry.tags)
        return PromptItem(
            title: entry.title,
            content: entry.content,
            tags: entry.tags,
            sourceTitle: resolvedSourceTitle(for: entry, catalogAuthor: author),
            sourceURL: entry.sourceURL ?? entrySourceURL(slug: entry.slug, repo: repo),
            sourceApp: nil,
            isPinned: entry.isPinned,
            createdAt: createdAt,
            updatedAt: createdAt,
            curatedSlug: entry.slug,
            curatedContentHash: hash
        )
    }

    /// Non-destructive incremental merge of a remote/bundled curated catalog into the user's local library:
    /// - Adds brand new entries (unless previously deleted by the user, or when `includeDismissed == true`).
    /// - Updates previously imported entries ONLY when the user has not locally modified them.
    /// - Adopts pre-existing unlinked local entries with identical content in-place (no duplicates).
    /// - Never deletes user prompts or overwrites user edits.
    public static func merge(
        catalog: CuratedPromptCatalog,
        into existing: [PromptItem],
        syncState: CuratedSyncState,
        includeDismissed: Bool = false,
        now: Date = Date(),
        repo: String = UpdateEngine.defaultRepo
    ) -> CuratedMergeResult {
        var resultPrompts = existing
        var dismissedSet = Set(syncState.dismissedSlugs.map { $0.lowercased() })
        var knownSet = Set(syncState.knownSlugs.map { $0.lowercased() })

        var addedItems: [PromptItem] = []
        var addedCount = 0
        var updatedCount = 0
        var linkedCount = 0
        var unchangedCount = 0
        var skippedCustomizedCount = 0
        var skippedDismissedCount = 0

        for (index, entry) in catalog.prompts.enumerated() {
            let slugKey = entry.slug.lowercased()
            knownSet.insert(slugKey)

            let remoteHash = contentHash(title: entry.title, content: entry.content, tags: entry.tags)
            let targetSourceTitle = resolvedSourceTitle(for: entry, catalogAuthor: catalog.author)
            let targetSourceURL = entry.sourceURL ?? entrySourceURL(slug: entry.slug, repo: repo)

            if let existingIndex = resultPrompts.firstIndex(where: { $0.curatedSlug?.lowercased() == slugKey }) {
                dismissedSet.remove(slugKey)
                let local = resultPrompts[existingIndex]
                let localHash = contentHash(title: local.title, content: local.content, tags: local.tags)

                if localHash == remoteHash {
                    if local.curatedContentHash != remoteHash {
                        resultPrompts[existingIndex].curatedContentHash = remoteHash
                    }
                    if local.sourceTitle == nil && local.sourceURL == nil {
                        resultPrompts[existingIndex].sourceTitle = targetSourceTitle
                        resultPrompts[existingIndex].sourceURL = targetSourceURL
                    }
                    unchangedCount += 1
                } else if local.curatedContentHash == nil || localHash == local.curatedContentHash {
                    resultPrompts[existingIndex].title = entry.title
                    resultPrompts[existingIndex].content = entry.content
                    resultPrompts[existingIndex].tags = entry.tags
                    resultPrompts[existingIndex].curatedSlug = entry.slug
                    resultPrompts[existingIndex].curatedContentHash = remoteHash
                    if local.sourceTitle == nil || local.sourceTitle == defaultSourceTitle || local.sourceTitle?.hasPrefix("精选 · ") == true {
                        resultPrompts[existingIndex].sourceTitle = targetSourceTitle
                    }
                    if local.sourceURL == nil || local.sourceURL?.contains("/prompts/README.md") == true {
                        resultPrompts[existingIndex].sourceURL = targetSourceURL
                    }
                    resultPrompts[existingIndex].updatedAt = now
                    updatedCount += 1
                } else {
                    skippedCustomizedCount += 1
                }
                continue
            }

            if !includeDismissed && dismissedSet.contains(slugKey) {
                skippedDismissedCount += 1
                continue
            }

            let entryContentKey = normalizedContentKey(entry.content)
            if let adoptIndex = resultPrompts.firstIndex(where: {
                $0.curatedSlug == nil && normalizedContentKey($0.content) == entryContentKey
            }) {
                dismissedSet.remove(slugKey)
                resultPrompts[adoptIndex].curatedSlug = entry.slug
                resultPrompts[adoptIndex].curatedContentHash = remoteHash
                if resultPrompts[adoptIndex].sourceTitle == nil && resultPrompts[adoptIndex].sourceURL == nil {
                    resultPrompts[adoptIndex].sourceTitle = targetSourceTitle
                    resultPrompts[adoptIndex].sourceURL = targetSourceURL
                }
                linkedCount += 1
                continue
            }

            dismissedSet.remove(slugKey)
            let timestamp = now.addingTimeInterval(-Double(index))
            let newItem = makePromptItem(
                from: entry,
                author: catalog.author,
                createdAt: timestamp,
                repo: repo
            )
            addedItems.append(newItem)
            addedCount += 1
        }

        if !addedItems.isEmpty {
            resultPrompts.insert(contentsOf: addedItems, at: 0)
        }

        let updatedSyncState = CuratedSyncState(
            lastSyncedAt: now,
            catalogUpdatedAt: catalog.updatedAt ?? syncState.catalogUpdatedAt,
            etag: syncState.etag,
            dismissedSlugs: Array(dismissedSet),
            knownSlugs: Array(knownSet)
        )

        return CuratedMergeResult(
            prompts: resultPrompts,
            syncState: updatedSyncState,
            addedCount: addedCount,
            updatedCount: updatedCount,
            linkedCount: linkedCount,
            unchangedCount: unchangedCount,
            skippedCustomizedCount: skippedCustomizedCount,
            skippedDismissedCount: skippedDismissedCount
        )
    }

    /// Loads bundled `curated-prompts.json` from the app bundle when available,
    /// falling back to the embedded snapshot (used in bare CLI/test runs).
    public static func loadBundledCatalog(bundle: Bundle = .main) -> CuratedPromptCatalog {
        if let url = bundle.url(forResource: "curated-prompts", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let catalog = try? decodeCatalog(from: data) {
            return catalog
        }
        return fallbackCatalog
    }

    /// Embedded snapshot of the author's curated prompts so first launch works completely offline.
    public static let fallbackCatalog = CuratedPromptCatalog(
        schemaVersion: 1,
        author: "mzopedia",
        updatedAt: "2026-12-11",
        prompts: [
            CuratedPromptEntry(
                slug: "align-goals",
                title: "需求对齐",
                content: "restate in your own words what you think my goals are and what the problem i'm trying to solve is",
                tags: ["编程"],
                summary: "开干前先让 AI 用自己的话复述你的目标与问题，防止理解跑偏。"
            ),
            CuratedPromptEntry(
                slug: "first-principles-100x",
                title: "100x",
                content: """
                我希望在不增加资源、不牺牲任何功能、正确性、稳定性和可维护性的前提下，把这个系统的{{ability}}能力提升100倍。
                请从第一性原理出发，重新审视整个系统。允许质疑所有现有的架构、技术选型和实现方式，甚至可以思考某些工作本身是否还有存在的必要。
                基于真实的代码和运行数据，寻找这个系统真正的性能极限。
                先充分探索，给我一份有证据、有收益评估、有验证方法的方案，暂时不要修改代码。
                """,
                tags: ["编程"],
                summary: "从第一性原理出发，在不加资源、不降质量前提下寻找系统的 100 倍能力上限。"
            ),
            CuratedPromptEntry(
                slug: "prune-agent-docs",
                title: "AI Agent 说明书瘦身",
                content: """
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
                """,
                tags: ["编程"],
                summary: "审计仓库内 AGENTS.md / skills / 规则文档，能转代码检查的转代码，并用盲测消融验证每段文字是否配得上上下文窗口。"
            ),
            CuratedPromptEntry(
                slug: "polish-motion",
                title: "优化产品动效",
                content: """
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
                """,
                tags: ["编程"],
                summary: "按「状态变化」全面审查产品动效，对齐苹果级克制、跟手、可打断与满帧体验。"
            ),
            CuratedPromptEntry(
                slug: "polish-ux",
                title: "优化用户体验",
                content: """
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
                """,
                tags: ["编程"],
                summary: "以「复杂留给系统，不要留给用户」为准则，系统性审查并修复产品交互与文案细节。"
            )
        ]
    )
}
