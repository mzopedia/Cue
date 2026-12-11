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
    public var curatedSlug: String?
    public var curatedContentHash: String?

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
        lastUsedAt: Date? = nil,
        curatedSlug: String? = nil,
        curatedContentHash: String? = nil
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
        self.curatedSlug = curatedSlug?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.curatedContentHash = curatedContentHash?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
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

    public var isCurated: Bool {
        curatedSlug != nil
    }

    public var displaySource: String? {
        if isCurated, let title = sourceTitle, !title.isEmpty {
            return title
        }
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
    static func starterPrompts(now: Date = Date(), bundle: Bundle = .main) -> [PromptItem] {
        let catalog = CuratedPromptEngine.loadBundledCatalog(bundle: bundle)
        return catalog.prompts.enumerated().map { index, entry in
            CuratedPromptEngine.makePromptItem(
                from: entry,
                author: catalog.author,
                createdAt: now.addingTimeInterval(-Double(index + 1) * 60)
            )
        }
    }
}

public extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
