import Foundation

public struct PromptLibraryEnvelope: Codable, Sendable {
    public var schemaVersion: Int
    public var updatedAt: Date
    public var prompts: [PromptItem]

    public init(schemaVersion: Int = 1, updatedAt: Date = Date(), prompts: [PromptItem]) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.prompts = prompts
    }
}

public final class PromptStorage: @unchecked Sendable {
    public let baseDirectory: URL
    public let promptsURL: URL
    public let settingsURL: URL
    public let curatedSyncURL: URL

    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(baseDirectory: URL? = nil) {
        let dir: URL
        if let custom = baseDirectory {
            dir = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            dir = appSupport.appendingPathComponent("Cue", isDirectory: true)
        }
        self.baseDirectory = dir
        self.promptsURL = dir.appendingPathComponent("prompts.json", isDirectory: false)
        self.settingsURL = dir.appendingPathComponent("settings.json", isDirectory: false)
        self.curatedSyncURL = dir.appendingPathComponent("curated-sync.json", isDirectory: false)

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func ensureDirectoryExists() throws {
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    public func loadPrompts() throws -> [PromptItem] {
        guard FileManager.default.fileExists(atPath: promptsURL.path) else {
            let catalog = CuratedPromptEngine.loadBundledCatalog()
            let now = Date()
            let starters = catalog.prompts.enumerated().map { index, entry in
                CuratedPromptEngine.makePromptItem(
                    from: entry,
                    author: catalog.author,
                    createdAt: now.addingTimeInterval(-Double(index + 1) * 60)
                )
            }
            try? savePrompts(starters)
            if !FileManager.default.fileExists(atPath: curatedSyncURL.path) {
                let initialSync = CuratedSyncState(
                    lastSyncedAt: nil,
                    catalogUpdatedAt: catalog.updatedAt,
                    etag: nil,
                    dismissedSlugs: [],
                    knownSlugs: catalog.prompts.map(\.slug)
                )
                try? saveCuratedSyncState(initialSync)
            }
            return starters
        }
        let data = try Data(contentsOf: promptsURL)
        if let envelope = try? decoder.decode(PromptLibraryEnvelope.self, from: data) {
            return envelope.prompts
        }
        return try decoder.decode([PromptItem].self, from: data)
    }

    public func savePrompts(_ prompts: [PromptItem]) throws {
        try ensureDirectoryExists()
        let envelope = PromptLibraryEnvelope(updatedAt: Date(), prompts: prompts)
        let data = try encoder.encode(envelope)
        try atomicWrite(data: data, to: promptsURL)
    }

    public func loadSettings() -> CueSettings {
        guard FileManager.default.fileExists(atPath: settingsURL.path),
              let data = try? Data(contentsOf: settingsURL),
              let loaded = try? decoder.decode(CueSettings.self, from: data) else {
            return CueSettings()
        }
        return loaded
    }

    public func saveSettings(_ settings: CueSettings) throws {
        try ensureDirectoryExists()
        let data = try encoder.encode(settings)
        try atomicWrite(data: data, to: settingsURL)
    }

    public func loadCuratedSyncState() -> CuratedSyncState {
        guard FileManager.default.fileExists(atPath: curatedSyncURL.path),
              let data = try? Data(contentsOf: curatedSyncURL),
              let loaded = try? decoder.decode(CuratedSyncState.self, from: data) else {
            return CuratedSyncState()
        }
        return loaded
    }

    public func saveCuratedSyncState(_ state: CuratedSyncState) throws {
        try ensureDirectoryExists()
        let data = try encoder.encode(state)
        try atomicWrite(data: data, to: curatedSyncURL)
    }

    public func exportMarkdown(prompts: [PromptItem]) -> String {
        var lines: [String] = ["# Cue Prompt Library", ""]
        for item in prompts {
            lines.append("## \(item.title)")
            var meta: [String] = []
            if item.isPinned { meta.append("置顶") }
            if !item.tags.isEmpty {
                meta.append(item.tags.map { "#\($0)" }.joined(separator: " "))
            }
            if let url = item.sourceURL {
                meta.append("来源: \(url)")
            } else if let app = item.sourceApp {
                meta.append("来源: \(app)")
            }
            if !meta.isEmpty {
                lines.append("> " + meta.joined(separator: " · "))
            }
            lines.append("")
            lines.append("```text")
            lines.append(item.content)
            lines.append("```")
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private func atomicWrite(data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic])
    }
}
