import Foundation

public struct PromptItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var content: String
    public var tags: [String]
    public var sourceTitle: String?
    public var sourceURL: String?
    public var sourceApp: String?
    public var isPinned: Bool
    public var usageCount: Int
    public var createdAt: Date
    public var updatedAt: Date
    public var lastUsedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        content: String,
        tags: [String] = [],
        sourceTitle: String? = nil,
        sourceURL: String? = nil,
        sourceApp: String? = nil,
        isPinned: Bool = false,
        usageCount: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        lastUsedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.tags = Self.normalizeTags(tags)
        self.sourceTitle = sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.sourceURL = sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.sourceApp = sourceApp?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.isPinned = isPinned
        self.usageCount = usageCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastUsedAt = lastUsedAt
    }

    public var variables: [String] {
        PromptEngine.extractVariables(from: content)
    }

    public var hasVariables: Bool {
        !variables.isEmpty
    }

    public var sourceDomain: String? {
        guard let raw = sourceURL, !raw.isEmpty else { return nil }
        if let url = URL(string: raw), let host = url.host, !host.isEmpty {
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }
        return nil
    }

    public var displaySource: String? {
        if let domain = sourceDomain {
            return domain
        }
        if let app = sourceApp, !app.isEmpty {
            return app
        }
        return sourceTitle
    }

    public static func normalizeTags(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in raw {
            let trimmed = item
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if seen.insert(key).inserted {
                result.append(trimmed)
            }
        }
        return result
    }

    public static func parseTagString(_ input: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",，;；\n")
        let parts = input
            .components(separatedBy: separators)
            .flatMap { segment -> [String] in
                segment.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            }
        return normalizeTags(parts)
    }
}

public extension PromptItem {
    static func starterPrompts(now: Date = Date()) -> [PromptItem] {
        [
            PromptItem(
                title: "毒舌产品总监",
                content: "请以一个挑剔但一针见血的产品总监视角，拆解 {{产品或想法}} 最致命的 3 个漏洞。不要客套，直接指出问题本质，并给出更轻量的替代方案。",
                tags: ["产品", "思考"],
                sourceTitle: "Prompt 精选",
                sourceURL: "https://x.com",
                sourceApp: "Safari",
                isPinned: true,
                createdAt: now.addingTimeInterval(-3600),
                updatedAt: now.addingTimeInterval(-3600)
            ),
            PromptItem(
                title: "费曼直觉翻译官",
                content: "把下面这段硬核概念用「厨房做菜」或日常生活的比喻讲给高中生听，严禁堆砌专业术语，最后给一个 20 字以内的核心直觉：{{概念}}",
                tags: ["学习"],
                sourceTitle: "Feynman Intuition Prompt",
                sourceURL: "https://reddit.com",
                sourceApp: "Safari",
                isPinned: false,
                createdAt: now.addingTimeInterval(-7200),
                updatedAt: now.addingTimeInterval(-7200)
            ),
            PromptItem(
                title: "代码审稿 · 只挑大坑",
                content: "审查以下 {{语言}} 代码：忽略命名风格与格式琐事，只指出竞态条件、空值/边界崩溃、资源泄漏和隐蔽性能陷阱，并给出最小修复补丁。",
                tags: ["编程"],
                sourceTitle: "Code Review Focus",
                sourceURL: "https://github.com",
                sourceApp: "Safari",
                isPinned: false,
                createdAt: now.addingTimeInterval(-10800),
                updatedAt: now.addingTimeInterval(-10800)
            ),
            PromptItem(
                title: "去 AI 味自然改写",
                content: "把下面这段文字改写成发给熟人同事的自然中文口吻：删掉「赋能、抓手、总而言之、值得注意的是」这类模板套话，保留全部关键信息与判断，句式长短有节奏。",
                tags: ["写作"],
                sourceTitle: "De-AI Rewrite",
                sourceURL: "https://v2ex.com",
                sourceApp: "Safari",
                isPinned: false,
                createdAt: now.addingTimeInterval(-14400),
                updatedAt: now.addingTimeInterval(-14400)
            )
        ]
    }
}

public extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
