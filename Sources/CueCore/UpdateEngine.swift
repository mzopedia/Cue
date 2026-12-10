import Foundation

public struct SemVer: Comparable, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: String?

    public init(major: Int, minor: Int, patch: Int, prerelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease
    }

    public init?(parsing raw: String) {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        guard !trimmed.isEmpty else { return nil }

        // Strip build metadata (+...)
        if let plusIdx = trimmed.firstIndex(of: "+") {
            trimmed = String(trimmed[..<plusIdx])
        }

        let corePart: String
        let prePart: String?
        if let dashIdx = trimmed.firstIndex(of: "-") {
            corePart = String(trimmed[..<dashIdx])
            let rest = String(trimmed[trimmed.index(after: dashIdx)...])
            prePart = rest.isEmpty ? nil : rest
        } else {
            corePart = trimmed
            prePart = nil
        }

        let comps = corePart.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(comps.count),
              let maj = Int(comps[0]), maj >= 0,
              let min = Int(comps[1]), min >= 0 else {
            return nil
        }
        let pat: Int
        if comps.count == 3 {
            guard let p = Int(comps[2]), p >= 0 else { return nil }
            pat = p
        } else {
            pat = 0
        }

        self.major = maj
        self.minor = min
        self.patch = pat
        self.prerelease = prePart
    }

    public var isPrerelease: Bool {
        prerelease != nil
    }

    public var description: String {
        if let prerelease {
            return "\(major).\(minor).\(patch)-\(prerelease)"
        }
        return "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: SemVer, rhs: SemVer) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (_?, nil): return true
        case (nil, _?): return false
        case (let l?, let r?): return l.localizedStandardCompare(r) == .orderedAscending
        }
    }
}

public struct ReleaseAssets: Equatable, Sendable {
    public let tag: String
    public let version: SemVer
    public let zipFilename: String
    public let zipURL: URL
    public let checksumsURL: URL
    public let releasePageURL: URL
}

public enum UpdateEngine {
    public static let defaultRepo = "mzopedia/Cue"

    public static func latestRedirectURL(repo: String = defaultRepo) -> URL {
        URL(string: "https://github.com/\(repo)/releases/latest")!
    }

    /// Extracts release tag from GitHub's `releases/latest` 302 Location header or final URL.
    public static func parseLatestTag(fromRedirectLocation raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let markerRange = trimmed.range(of: "/releases/tag/") else { return nil }
        var tail = String(trimmed[markerRange.upperBound...])
        if let qIdx = tail.firstIndex(of: "?") {
            tail = String(tail[..<qIdx])
        }
        if let hIdx = tail.firstIndex(of: "#") {
            tail = String(tail[..<hIdx])
        }
        tail = tail.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        return tail.isEmpty ? nil : tail
    }

    /// Returns true only when `latestTag` is a valid stable release strictly newer than `currentVersion`.
    public static func shouldOfferUpdate(currentVersion: String, latestTag: String) -> Bool {
        guard let current = SemVer(parsing: currentVersion),
              let latest = SemVer(parsing: latestTag) else {
            return false
        }
        if latest.isPrerelease { return false }
        return latest > current
    }

    public static func releaseAssets(forTag tag: String, repo: String = defaultRepo) -> ReleaseAssets? {
        guard let ver = SemVer(parsing: tag) else { return nil }
        let normalizedTag = tag.hasPrefix("v") ? tag : "v\(ver.description)"
        let zipFilename = "Cue-\(normalizedTag)-macOS-arm64.zip"
        let sumsFilename = "Cue-\(normalizedTag)-SHA256SUMS.txt"
        guard let zipURL = URL(string: "https://github.com/\(repo)/releases/download/\(normalizedTag)/\(zipFilename)"),
              let checksumsURL = URL(string: "https://github.com/\(repo)/releases/download/\(normalizedTag)/\(sumsFilename)"),
              let pageURL = URL(string: "https://github.com/\(repo)/releases/tag/\(normalizedTag)") else {
            return nil
        }
        return ReleaseAssets(
            tag: normalizedTag,
            version: ver,
            zipFilename: zipFilename,
            zipURL: zipURL,
            checksumsURL: checksumsURL,
            releasePageURL: pageURL
        )
    }

    /// Parses standard `shasum -a 256` output and returns the lowercase 64-hex digest for `filename`.
    public static func parseExpectedSHA256(fromSumsText text: String, filename: String) -> String? {
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count == 2 else { continue }
            let digest = String(parts[0]).lowercased()
            var candidate = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            if candidate.hasPrefix("*") {
                candidate.removeFirst()
            }
            if candidate.hasPrefix("./") {
                candidate.removeFirst(2)
            }
            guard digest.count == 64,
                  digest.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) }) else {
                continue
            }
            if candidate == filename || (candidate as NSString).lastPathComponent == filename {
                return digest
            }
        }
        return nil
    }
}
