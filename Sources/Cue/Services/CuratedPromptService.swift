import CueCore
import Foundation

struct PendingCuratedUpdate: Equatable {
    let catalog: CuratedPromptCatalog
    let etag: String?
    let addedCount: Int
    let updatedCount: Int

    var totalChangeCount: Int {
        addedCount + updatedCount
    }

    var shortPillTitle: String {
        if addedCount > 0 && updatedCount > 0 {
            return "精选 +\(addedCount)/改\(updatedCount)"
        } else if addedCount > 0 {
            return "+\(addedCount) 条精选"
        } else {
            return "更新 \(updatedCount) 条精选"
        }
    }

    var menuSummary: String {
        var parts: [String] = []
        if addedCount > 0 { parts.append("新增 \(addedCount) 条") }
        if updatedCount > 0 { parts.append("修订 \(updatedCount) 条") }
        return parts.joined(separator: "、")
    }
}

struct CuratedSyncSummary: Equatable {
    let addedCount: Int
    let updatedCount: Int
    let linkedCount: Int
    let skippedCustomizedCount: Int
    let catalogCount: Int
    let syncedAt: Date
}

enum CuratedSyncStatus: Equatable {
    case idle
    case checking
    case syncing
    case upToDate(lastSynced: Date?, catalogCount: Int?)
    case available(PendingCuratedUpdate)
    case synced(CuratedSyncSummary)
    case failed(message: String)

    var pendingUpdate: PendingCuratedUpdate? {
        if case .available(let pending) = self { return pending }
        return nil
    }

    var isBusy: Bool {
        switch self {
        case .checking, .syncing:
            return true
        default:
            return false
        }
    }
}

private enum CatalogFetchResult {
    case notModified
    case fetched(CuratedPromptCatalog, etag: String?)
}

private enum CatalogFetchError: LocalizedError {
    case httpStatus(Int)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .httpStatus(404):
            return "Git 仓库中未找到 prompts/curated.json"
        case .httpStatus(let code):
            return "拉取失败（HTTP \(code)）"
        case .invalidResponse:
            return "未收到有效的 HTTP 响应"
        }
    }
}

@MainActor
final class CuratedPromptService: ObservableObject {
    @Published private(set) var status: CuratedSyncStatus = .idle

    let repo: String
    let branch: String

    private var periodicTimer: Timer?
    private var initialCheckWorkItem: DispatchWorkItem?
    private var inFlightTask: Task<Void, Never>?
    private var snapshotProvider: (() -> (prompts: [PromptItem], syncState: CuratedSyncState))?

    init(
        repo: String = UpdateEngine.defaultRepo,
        branch: String = CuratedPromptEngine.defaultBranch
    ) {
        self.repo = repo
        self.branch = branch
    }

    var readmeURL: URL {
        CuratedPromptEngine.readmePageURL(repo: repo, branch: branch)
    }

    var submitPromptURL: URL {
        CuratedPromptEngine.submitPromptURL(repo: repo)
    }

    func configureAutoCheck(
        enabled: Bool,
        snapshotProvider: @escaping () -> (prompts: [PromptItem], syncState: CuratedSyncState)
    ) {
        self.snapshotProvider = snapshotProvider
        periodicTimer?.invalidate()
        periodicTimer = nil
        initialCheckWorkItem?.cancel()
        initialCheckWorkItem = nil

        guard enabled else { return }

        // Quiet background check 8 seconds after launch (staggered from app binary update check),
        // then every 2 hours using HTTP ETag so unchanged checks are tiny 304 responses.
        let work = DispatchWorkItem { [weak self] in
            self?.checkSilentlyIfConfigured()
        }
        initialCheckWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)

        periodicTimer = Timer.scheduledTimer(withTimeInterval: 2 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkSilentlyIfConfigured()
            }
        }
    }

    func checkSilentlyIfConfigured() {
        guard let provider = snapshotProvider else { return }
        guard inFlightTask == nil else { return }

        let snapshot = provider()
        let repo = self.repo
        let branch = self.branch
        let knownEtag = snapshot.syncState.etag

        inFlightTask = Task { [weak self] in
            defer {
                Task { @MainActor in
                    self?.inFlightTask = nil
                }
            }

            do {
                let result = try await Self.fetchCatalog(repo: repo, branch: branch, ifNoneMatch: knownEtag)
                await MainActor.run {
                    guard let self, let liveProvider = self.snapshotProvider else { return }
                    let live = liveProvider()
                    switch result {
                    case .notModified:
                        if case .idle = self.status {
                            self.status = .upToDate(lastSynced: live.syncState.lastSyncedAt, catalogCount: nil)
                        }
                    case .fetched(let catalog, let etag):
                        let preview = CuratedPromptEngine.merge(
                            catalog: catalog,
                            into: live.prompts,
                            syncState: live.syncState,
                            includeDismissed: false,
                            repo: repo
                        )
                        if preview.hasVisibleChanges {
                            self.status = .available(
                                PendingCuratedUpdate(
                                    catalog: catalog,
                                    etag: etag,
                                    addedCount: preview.addedCount,
                                    updatedCount: preview.updatedCount
                                )
                            )
                        } else {
                            self.status = .upToDate(
                                lastSynced: live.syncState.lastSyncedAt,
                                catalogCount: catalog.prompts.count
                            )
                        }
                    }
                }
            } catch {
                // Silent background checks never interrupt offline users.
            }
        }
    }

    /// Manually fetches latest `prompts/curated.json` directly from Git (independent of app releases)
    /// and merges it cleanly into the live prompt library.
    func syncNow(
        includeDismissed: Bool = false,
        currentPrompts: @escaping () -> [PromptItem],
        currentSyncState: @escaping () -> CuratedSyncState,
        onMerged: @escaping (CuratedMergeResult, CuratedPromptCatalog, String?) -> Void,
        onError: @escaping (String) -> Void
    ) {
        inFlightTask?.cancel()
        inFlightTask = nil
        status = .syncing

        let repo = self.repo
        let branch = self.branch

        inFlightTask = Task { [weak self] in
            defer {
                Task { @MainActor in
                    self?.inFlightTask = nil
                }
            }

            do {
                let result = try await Self.fetchCatalog(repo: repo, branch: branch, ifNoneMatch: nil)
                guard !Task.isCancelled else { return }
                guard case .fetched(let catalog, let etag) = result else { return }

                await MainActor.run {
                    guard let self else { return }
                    let merged = CuratedPromptEngine.merge(
                        catalog: catalog,
                        into: currentPrompts(),
                        syncState: currentSyncState(),
                        includeDismissed: includeDismissed,
                        repo: repo
                    )
                    onMerged(merged, catalog, etag)
                    self.markSyncCompleted(merged: merged, catalog: catalog)
                }
            } catch {
                guard !Task.isCancelled else { return }
                let message = Self.friendlyErrorMessage(error)
                await MainActor.run {
                    guard let self else { return }
                    self.status = .failed(message: message)
                    onError(message)
                }
            }
        }
    }

    func markSyncCompleted(merged: CuratedMergeResult, catalog: CuratedPromptCatalog) {
        if merged.hasVisibleChanges || merged.linkedCount > 0 || merged.skippedCustomizedCount > 0 {
            status = .synced(
                CuratedSyncSummary(
                    addedCount: merged.addedCount,
                    updatedCount: merged.updatedCount,
                    linkedCount: merged.linkedCount,
                    skippedCustomizedCount: merged.skippedCustomizedCount,
                    catalogCount: catalog.prompts.count,
                    syncedAt: merged.syncState.lastSyncedAt ?? Date()
                )
            )
        } else {
            status = .upToDate(
                lastSynced: merged.syncState.lastSyncedAt ?? Date(),
                catalogCount: catalog.prompts.count
            )
        }
    }

    /// Re-evaluates any staged `.available` banner after local prompt mutations (e.g. deletions/edits).
    func refreshPendingAgainstLiveState(prompts: [PromptItem], syncState: CuratedSyncState) {
        guard case .available(let pending) = status else { return }
        let preview = CuratedPromptEngine.merge(
            catalog: pending.catalog,
            into: prompts,
            syncState: syncState,
            includeDismissed: false,
            repo: repo
        )
        if preview.hasVisibleChanges {
            status = .available(
                PendingCuratedUpdate(
                    catalog: pending.catalog,
                    etag: pending.etag,
                    addedCount: preview.addedCount,
                    updatedCount: preview.updatedCount
                )
            )
        } else {
            status = .upToDate(
                lastSynced: syncState.lastSyncedAt,
                catalogCount: pending.catalog.prompts.count
            )
        }
    }

    // MARK: - Networking

    private static func fetchCatalog(
        repo: String,
        branch: String,
        ifNoneMatch: String?
    ) async throws -> CatalogFetchResult {
        let url = CuratedPromptEngine.rawCatalogURL(repo: repo, branch: branch)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.requestCachePolicy = .reloadIgnoringLocalCacheData

        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Cue-macOS", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let etag = ifNoneMatch, !etag.isEmpty {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CatalogFetchError.invalidResponse
        }

        if http.statusCode == 304 {
            return .notModified
        }
        guard (200...299).contains(http.statusCode) else {
            throw CatalogFetchError.httpStatus(http.statusCode)
        }

        let catalog = try CuratedPromptEngine.decodeCatalog(from: data)
        let etag = http.value(forHTTPHeaderField: "ETag")
        return .fetched(catalog, etag: etag)
    }

    private static func friendlyErrorMessage(_ error: Error) -> String {
        if let fetchErr = error as? CatalogFetchError, let desc = fetchErr.errorDescription {
            return desc
        }
        if let catalogErr = error as? CuratedCatalogError, let desc = catalogErr.errorDescription {
            return desc
        }
        if let urlErr = error as? URLError {
            switch urlErr.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return "当前网络不可用，请联网后重试"
            case .timedOut:
                return "连接 GitHub 超时，请稍后重试"
            default:
                return "网络请求失败：\(urlErr.localizedDescription)"
            }
        }
        if error is DecodingError {
            return "远端 curated.json 格式解析失败"
        }
        return error.localizedDescription
    }
}
