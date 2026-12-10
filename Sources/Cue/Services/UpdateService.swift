import AppKit
import CryptoKit
import CueCore
import Foundation

struct ReadyUpdate: Equatable {
    let tag: String
    let version: SemVer
    let stagedAppURL: URL
    let releasePageURL: URL
    let signMode: String
}

enum UpdateStatus: Equatable {
    case idle
    case checking
    case upToDate(lastChecked: Date)
    case preparing(tag: String)
    case readyToInstall(ReadyUpdate)
    case failed(stage: String, message: String)

    var readyUpdate: ReadyUpdate? {
        if case .readyToInstall(let update) = self { return update }
        return nil
    }
}

private final class RedirectProbeDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    var capturedLocation: String?

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        if let loc = response.value(forHTTPHeaderField: "Location") ?? request.url?.absoluteString {
            capturedLocation = loc
        }
        // Stop on the first redirect so we never fetch the full HTML page
        completionHandler(nil)
    }
}

@MainActor
final class UpdateService: ObservableObject {
    @Published private(set) var status: UpdateStatus = .idle

    let currentVersion: String
    private let repo: String
    private let cacheRoot: URL
    private let readyRoot: URL
    private let justUpdatedMarker: URL

    private var periodicTimer: Timer?
    private var inFlightTask: Task<Void, Never>?
    private var skippedTagOnFailure: String?

    init(repo: String = UpdateEngine.defaultRepo) {
        self.repo = repo
        self.currentVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches", isDirectory: true)
        self.cacheRoot = caches.appendingPathComponent("com.cue.app/updates", isDirectory: true)
        self.readyRoot = cacheRoot.appendingPathComponent("ready", isDirectory: true)
        self.justUpdatedMarker = cacheRoot.appendingPathComponent("just-updated.txt", isDirectory: false)
    }

    var canSelfUpdateCurrentBundle: Bool {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension == "app" else { return false }
        let parent = appURL.deletingLastPathComponent()
        return FileManager.default.isWritableFile(atPath: parent.path)
    }

    /// Runs orphan cleanup and returns a recently completed update tag if Cue just restarted from an upgrade.
    func startupHousekeeping() -> String? {
        var updatedTag: String?
        if let raw = try? String(contentsOf: justUpdatedMarker, encoding: .utf8) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                updatedTag = trimmed
            }
            try? FileManager.default.removeItem(at: justUpdatedMarker)
        }
        cleanupOrphanedFiles()
        return updatedTag
    }

    func configureAutoCheck(enabled: Bool) {
        periodicTimer?.invalidate()
        periodicTimer = nil
        guard enabled else { return }

        // Check quietly 15 seconds after launch, then every 4 hours
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
            guard let self else { return }
            self.checkForUpdates(manual: false)
        }
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 4 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkForUpdates(manual: false)
            }
        }
    }

    func checkForUpdates(manual: Bool) {
        if inFlightTask != nil { return }
        if manual {
            skippedTagOnFailure = nil
            status = .checking
        }

        let currentVer = self.currentVersion
        let repo = self.repo
        let cacheRoot = self.cacheRoot
        let readyRoot = self.readyRoot
        let currentAppURL = Bundle.main.bundleURL
        let skippedTag = self.skippedTagOnFailure

        inFlightTask = Task { [weak self] in
            defer {
                Task { @MainActor in
                    self?.inFlightTask = nil
                }
            }

            do {
                guard let latestTag = try await Self.fetchLatestReleaseTag(repo: repo) else {
                    await MainActor.run {
                        guard let self else { return }
                        if manual {
                            self.status = .failed(stage: "探测版本", message: "未能解析最新版本标签")
                        }
                    }
                    return
                }

                guard UpdateEngine.shouldOfferUpdate(currentVersion: currentVer, latestTag: latestTag) else {
                    await MainActor.run {
                        guard let self else { return }
                        self.cleanupAllReadyCaches()
                        self.status = .upToDate(lastChecked: Date())
                    }
                    return
                }

                if !manual, skippedTag == latestTag {
                    return
                }

                guard let assets = UpdateEngine.releaseAssets(forTag: latestTag, repo: repo) else {
                    return
                }

                await MainActor.run {
                    guard let self else { return }
                    if manual {
                        self.status = .preparing(tag: assets.tag)
                    }
                }

                // Reuse already-verified staged bundle if present & still passes strict codesign
                let readyDir = readyRoot.appendingPathComponent(assets.tag, isDirectory: true)
                let readyAppURL = readyDir.appendingPathComponent("Cue.app", isDirectory: true)
                if FileManager.default.fileExists(atPath: readyAppURL.path),
                   Self.verifyStrictCodesign(appURL: readyAppURL) {
                    let signMode = Self.detectSignMode(appURL: readyAppURL)
                    let ready = ReadyUpdate(
                        tag: assets.tag,
                        version: assets.version,
                        stagedAppURL: readyAppURL,
                        releasePageURL: assets.releasePageURL,
                        signMode: signMode
                    )
                    await MainActor.run {
                        self?.status = .readyToInstall(ready)
                    }
                    return
                }

                // Download, verify SHA-256, preserve icon & persistent codesign, strict verify
                let prepared = try await Self.downloadAndStage(
                    assets: assets,
                    currentAppURL: currentAppURL,
                    cacheRoot: cacheRoot,
                    readyRoot: readyRoot
                )

                await MainActor.run {
                    self?.skippedTagOnFailure = nil
                    self?.status = .readyToInstall(prepared)
                }
            } catch let err as UpdaterError {
                await MainActor.run {
                    guard let self else { return }
                    if !manual, let tag = err.tag {
                        self.skippedTagOnFailure = tag
                    }
                    // Keep Launcher quiet on background failure; record diagnostic detail in Settings
                    self.status = .failed(stage: err.stage, message: err.message)
                }
            } catch {
                await MainActor.run {
                    guard let self else { return }
                    self.status = .failed(stage: "网络请求", message: error.localizedDescription)
                }
            }
        }
    }

    /// Launches a detached cold-swap helper that waits for Cue to exit, atomically swaps the bundle
    /// with `.prev` rollback on failure, and relaunches the new version cleanly.
    func installReadyUpdate() -> String? {
        guard let ready = status.readyUpdate else {
            return "当前没有已就绪的更新包"
        }

        let targetAppURL = Bundle.main.bundleURL
        guard targetAppURL.pathExtension == "app" else {
            NSWorkspace.shared.open(ready.releasePageURL)
            return "当前以开发二进制运行，已打开 Release 页面"
        }

        let parentDir = targetAppURL.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parentDir.path) else {
            NSWorkspace.shared.open(ready.releasePageURL)
            return "应用所在目录不可写，已打开 Release 页面手动下载"
        }

        guard FileManager.default.fileExists(atPath: ready.stagedAppURL.path),
              Self.verifyStrictCodesign(appURL: ready.stagedAppURL) else {
            status = .failed(stage: "安装前复检", message: "暂存更新包校验失效，请重新检查更新")
            cleanupAllReadyCaches()
            return "暂存更新包已失效，请重新检查更新"
        }

        do {
            try FileManager.default.createDirectory(at: cacheRoot, withIntermediateDirectories: true)
            let helperURL = cacheRoot.appendingPathComponent("cue-upgrade-helper.sh")
            try Self.coldSwapHelperScript.write(to: helperURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helperURL.path)

            let pidStr = String(ProcessInfo.processInfo.processIdentifier)
            let logURL = cacheRoot.appendingPathComponent("last-upgrade.log")

            // Launch completely detached via nohup background subshell so NSApp.terminate never kills it
            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/bash")
            launcher.arguments = [
                "-c",
                "nohup /bin/bash \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\" >\"$7\" 2>&1 </dev/null &",
                "--",
                helperURL.path,
                pidStr,
                ready.stagedAppURL.path,
                targetAppURL.path,
                ready.tag,
                justUpdatedMarker.path,
                logURL.path
            ]
            try launcher.run()
            launcher.waitUntilExit()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                NSApp.terminate(nil)
            }
            return nil
        } catch {
            status = .failed(stage: "启动升级器", message: error.localizedDescription)
            return "无法启动冷替换进程：\(error.localizedDescription)"
        }
    }

    // MARK: - Private Network & Staging Pipeline (off main actor)

    private struct UpdaterError: Error {
        let stage: String
        let message: String
        let tag: String?
    }

    private nonisolated static func fetchLatestReleaseTag(repo: String) async throws -> String? {
        let delegate = RedirectProbeDelegate()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 15
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        var req = URLRequest(url: UpdateEngine.latestRedirectURL(repo: repo))
        req.httpMethod = "HEAD"
        req.setValue("Cue-Updater/1.0", forHTTPHeaderField: "User-Agent")

        let (_, response) = try await session.data(for: req)
        if let loc = delegate.capturedLocation, let tag = UpdateEngine.parseLatestTag(fromRedirectLocation: loc) {
            return tag
        }
        if let finalURL = response.url?.absoluteString, let tag = UpdateEngine.parseLatestTag(fromRedirectLocation: finalURL) {
            return tag
        }
        return nil
    }

    private nonisolated static func downloadAndStage(
        assets: ReleaseAssets,
        currentAppURL: URL,
        cacheRoot: URL,
        readyRoot: URL
    ) async throws -> ReadyUpdate {
        let fm = FileManager.default
        try fm.createDirectory(at: cacheRoot, withIntermediateDirectories: true)

        let stageDir = cacheRoot.appendingPathComponent("stage-\(assets.tag)-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stageDir) }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 120
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        // 1. Download SHA256SUMS.txt
        let sumsData: Data
        do {
            let (data, resp) = try await session.data(from: assets.checksumsURL)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw UpdaterError(stage: "拉取校验清单", message: "未找到 \(assets.tag) 的校验清单", tag: assets.tag)
            }
            sumsData = data
        } catch let e as UpdaterError {
            throw e
        } catch {
            throw UpdaterError(stage: "拉取校验清单", message: error.localizedDescription, tag: assets.tag)
        }

        guard let sumsText = String(data: sumsData, encoding: .utf8),
              let expectedSHA = UpdateEngine.parseExpectedSHA256(fromSumsText: sumsText, filename: assets.zipFilename) else {
            throw UpdaterError(stage: "解析校验清单", message: "校验清单缺少 \(assets.zipFilename) 的 SHA-256", tag: assets.tag)
        }

        // 2. Download ZIP archive
        let zipLocalURL = stageDir.appendingPathComponent(assets.zipFilename)
        do {
            let (tmpURL, resp) = try await session.download(from: assets.zipURL)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw UpdaterError(stage: "下载更新包", message: "下载 \(assets.zipFilename) 失败", tag: assets.tag)
            }
            try fm.moveItem(at: tmpURL, to: zipLocalURL)
        } catch let e as UpdaterError {
            throw e
        } catch {
            throw UpdaterError(stage: "下载更新包", message: error.localizedDescription, tag: assets.tag)
        }

        // 3. Strict SHA-256 verification
        let actualSHA = try sha256Hex(of: zipLocalURL)
        guard actualSHA == expectedSHA else {
            throw UpdaterError(stage: "校验完整性", message: "SHA-256 不匹配，已丢弃更新包", tag: assets.tag)
        }

        // 4. Extract ZIP in sandbox via ditto
        let extractDir = stageDir.appendingPathComponent("extracted", isDirectory: true)
        try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
        let dittoResult = runTool("/usr/bin/ditto", ["-x", "-k", zipLocalURL.path, extractDir.path])
        guard dittoResult.status == 0 else {
            throw UpdaterError(stage: "解压更新包", message: "ditto 解压失败", tag: assets.tag)
        }

        let stagedApp = extractDir.appendingPathComponent("Cue.app", isDirectory: true)
        let plistURL = stagedApp.appendingPathComponent("Contents/Info.plist")
        guard fm.fileExists(atPath: plistURL.path),
              let plist = NSDictionary(contentsOf: plistURL),
              (plist["CFBundleIdentifier"] as? String) == "com.cue.app" else {
            throw UpdaterError(stage: "校验包结构", message: "解压产物不是有效的 Cue.app", tag: assets.tag)
        }

        // 5. Preserve custom icon if the current installation uses one
        var modifiedBundle = false
        let currentMetaURL = currentAppURL.appendingPathComponent("Contents/Resources/cue-build-meta.json")
        let currentIconURL = currentAppURL.appendingPathComponent("Contents/Resources/AppIcon.icns")
        let stagedMetaURL = stagedApp.appendingPathComponent("Contents/Resources/cue-build-meta.json")
        if let metaStr = try? String(contentsOf: currentMetaURL, encoding: .utf8),
           metaStr.contains("\"customIcon\": true"),
           fm.fileExists(atPath: currentIconURL.path) {
            let dstIcon = stagedApp.appendingPathComponent("Contents/Resources/AppIcon.icns")
            try? fm.removeItem(at: dstIcon)
            try? fm.copyItem(at: currentIconURL, to: dstIcon)
            if let stagedMeta = try? String(contentsOf: stagedMetaURL, encoding: .utf8) {
                let updatedMeta = stagedMeta.replacingOccurrences(of: "\"customIcon\": false", with: "\"customIcon\": true")
                try? updatedMeta.write(to: stagedMetaURL, atomically: true, encoding: .utf8)
            }
            modifiedBundle = true
        }

        // 6. Preserve persistent local codesigning identity (keeps macOS Accessibility TCC alive!)
        let persistentIdentity = resolvePersistentCodesignIdentity(currentAppURL: currentAppURL)
        let finalSignMode: String

        // Strip quarantine first
        _ = runTool("/usr/bin/xattr", ["-dr", "com.apple.quarantine", stagedApp.path])

        if let identityHash = persistentIdentity {
            // Refresh binary inode before signing (Apple Silicon cs_blob safety)
            refreshExecutableInode(appURL: stagedApp)
            let signRes = runTool("/usr/bin/codesign", [
                "--force", "--sign", identityHash, "--identifier", "com.cue.app", stagedApp.path
            ])
            guard signRes.status == 0 else {
                throw UpdaterError(stage: "本机证书续签", message: "无法使用本机证书签名（\(signRes.stderr.prefix(80))）", tag: assets.tag)
            }
            finalSignMode = "persistent"
        } else if modifiedBundle {
            refreshExecutableInode(appURL: stagedApp)
            let signRes = runTool("/usr/bin/codesign", [
                "--force", "--sign", "-", "--identifier", "com.cue.app", stagedApp.path
            ])
            guard signRes.status == 0 else {
                throw UpdaterError(stage: "重签更新包", message: "ad-hoc 重签失败", tag: assets.tag)
            }
            finalSignMode = "adhoc"
        } else {
            finalSignMode = detectSignMode(appURL: stagedApp)
        }

        // 7. Strict codesign verification BEFORE surfacing to UI
        guard verifyStrictCodesign(appURL: stagedApp) else {
            throw UpdaterError(stage: "严格验签", message: "codesign --verify --strict 未通过", tag: assets.tag)
        }

        // 8. Promote verified bundle into clean single-slot ready cache
        try? fm.removeItem(at: readyRoot)
        let targetReadyDir = readyRoot.appendingPathComponent(assets.tag, isDirectory: true)
        try fm.createDirectory(at: targetReadyDir, withIntermediateDirectories: true)
        let finalStagedApp = targetReadyDir.appendingPathComponent("Cue.app", isDirectory: true)
        try fm.moveItem(at: stagedApp, to: finalStagedApp)

        return ReadyUpdate(
            tag: assets.tag,
            version: assets.version,
            stagedAppURL: finalStagedApp,
            releasePageURL: assets.releasePageURL,
            signMode: finalSignMode
        )
    }

    private nonisolated static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: 256 * 1024)
            if chunk.isEmpty { return false }
            hasher.update(data: chunk)
            return true
        }) {}
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private nonisolated static func refreshExecutableInode(appURL: URL) {
        let execURL = appURL.appendingPathComponent("Contents/MacOS/Cue")
        let tmpURL = appURL.appendingPathComponent("Contents/MacOS/Cue.inode")
        let fm = FileManager.default
        if fm.fileExists(atPath: execURL.path) {
            try? fm.removeItem(at: tmpURL)
            if (try? fm.copyItem(at: execURL, to: tmpURL)) != nil {
                _ = try? fm.replaceItemAt(execURL, withItemAt: tmpURL)
            }
        }
    }

    private nonisolated static func resolvePersistentCodesignIdentity(currentAppURL: URL) -> String? {
        // 1. Prefer the exact Authority currently signing the running Cue.app
        var preferredName = "Cue Local Codesign"
        if currentAppURL.pathExtension == "app" {
            let info = runTool("/usr/bin/codesign", ["-dvv", currentAppURL.path])
            let combined = info.stdout + "\n" + info.stderr
            for line in combined.components(separatedBy: .newlines) {
                if line.hasPrefix("Authority=") {
                    let auth = String(line.dropFirst("Authority=".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !auth.isEmpty {
                        preferredName = auth
                        break
                    }
                }
            }
        }

        // 2. Find matching valid codesigning identity hash in login keychain
        let ids = runTool("/usr/bin/security", ["find-identity", "-v", "-p", "codesigning"])
        guard ids.status == 0 else { return nil }
        for line in ids.stdout.components(separatedBy: .newlines) {
            guard line.contains("\"\(preferredName)\"") else { continue }
            let tokens = line.split(whereSeparator: { $0.isWhitespace })
            if tokens.count >= 2, tokens[1].count == 40 {
                return String(tokens[1]).uppercased()
            }
        }
        return nil
    }

    private nonisolated static func verifyStrictCodesign(appURL: URL) -> Bool {
        runTool("/usr/bin/codesign", ["--verify", "--strict", appURL.path]).status == 0
    }

    private nonisolated static func detectSignMode(appURL: URL) -> String {
        let info = runTool("/usr/bin/codesign", ["-dvv", appURL.path])
        let combined = info.stdout + "\n" + info.stderr
        return combined.contains("Authority=") ? "persistent" : "adhoc"
    }

    private nonisolated static func runTool(_ path: String, _ args: [String]) -> (status: Int32, stdout: String, stderr: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        do {
            try proc.run()
            proc.waitUntilExit()
            let out = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            return (proc.terminationStatus, out, err)
        } catch {
            return (-1, "", error.localizedDescription)
        }
    }

    private func cleanupOrphanedFiles() {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: cacheRoot, includingPropertiesForKeys: nil) else {
            return
        }
        for url in entries {
            let name = url.lastPathComponent
            if name.hasPrefix("stage-") {
                try? fm.removeItem(at: url)
            }
        }
        // If current version is already >= any cached ready version, clean up stale ready cache
        if let readyEntries = try? fm.contentsOfDirectory(at: readyRoot, includingPropertiesForKeys: nil) {
            for dir in readyEntries {
                if !UpdateEngine.shouldOfferUpdate(currentVersion: currentVersion, latestTag: dir.lastPathComponent) {
                    try? fm.removeItem(at: dir)
                }
            }
        }
    }

    private func cleanupAllReadyCaches() {
        try? FileManager.default.removeItem(at: readyRoot)
    }

    // Detached zero-dependency atomic cold-swap script (APFS same-volume replace + automatic .prev rollback)
    private nonisolated static let coldSwapHelperScript = """
    #!/bin/bash
    set -u

    OLD_PID="$1"
    STAGED_APP="$2"
    TARGET_APP="$3"
    NEW_TAG="$4"
    MARKER_FILE="$5"

    echo "[cue-upgrade] start pid=$OLD_PID tag=$NEW_TAG target=$TARGET_APP"

    # 1. Wait cleanly for old Cue process to exit completely
    for _ in $(seq 1 80); do
      if ! kill -0 "$OLD_PID" 2>/dev/null; then
        break
      fi
      sleep 0.15
    done
    if kill -0 "$OLD_PID" 2>/dev/null; then
      kill -TERM "$OLD_PID" 2>/dev/null || true
      sleep 0.5
    fi

    # 2. Verify staged app still exists and passes strict codesign
    if [ ! -d "$STAGED_APP" ] || ! /usr/bin/codesign --verify --strict "$STAGED_APP" >/dev/null 2>&1; then
      echo "[cue-upgrade] staged app invalid, aborting"
      /usr/bin/open -n "$TARGET_APP" >/dev/null 2>&1 || true
      exit 1
    fi

    PARENT_DIR="$(dirname "$TARGET_APP")"
    STAGING_SLOT="$PARENT_DIR/.Cue.app.staging.$$"
    BACKUP_SLOT="$PARENT_DIR/.Cue.app.prev.$$"
    rm -rf "$STAGING_SLOT" "$BACKUP_SLOT"

    rollback() {
      echo "[cue-upgrade] error encountered, rolling back"
      rm -rf "$STAGING_SLOT"
      if [ -d "$BACKUP_SLOT" ] && [ ! -d "$TARGET_APP" ]; then
        mv "$BACKUP_SLOT" "$TARGET_APP" || true
      fi
      /usr/bin/open -n "$TARGET_APP" >/dev/null 2>&1 || true
      exit 1
    }

    # 3. Same-volume copy & atomic swap
    cp -R -p "$STAGED_APP" "$STAGING_SLOT" || rollback
    /usr/bin/xattr -dr com.apple.quarantine "$STAGING_SLOT" >/dev/null 2>&1 || true

    if [ -d "$TARGET_APP" ]; then
      mv "$TARGET_APP" "$BACKUP_SLOT" || rollback
    fi

    mv "$STAGING_SLOT" "$TARGET_APP" || rollback

    if ! /usr/bin/codesign --verify --strict "$TARGET_APP" >/dev/null 2>&1; then
      rm -rf "$TARGET_APP"
      rollback
    fi

    # 4. Success: remove backup & staged cache, write welcome marker, clean-env relaunch
    rm -rf "$BACKUP_SLOT"
    rm -rf "$(dirname "$STAGED_APP")"
    printf '%s\\n' "$NEW_TAG" > "$MARKER_FILE" 2>/dev/null || true

    echo "[cue-upgrade] atomic swap succeeded, relaunching $TARGET_APP"
    env -i HOME="$HOME" PATH="/usr/bin:/bin:/usr/sbin:/sbin" /usr/bin/open -n "$TARGET_APP"
    """
}
