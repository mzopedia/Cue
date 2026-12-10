import Foundation

public enum PromptSegment: Equatable, Sendable {
    case text(String)
    case variable(String)
}

public enum PromptEngine {
    private static let variableRegex: NSRegularExpression = {
        try! NSRegularExpression(pattern: #"\{\{\s*([^{}\n]+?)\s*\}\}"#)
    }()

    /// Extracts unique variable names in order of first appearance.
    public static func extractVariables(from content: String) -> [String] {
        let nsRange = NSRange(content.startIndex..<content.endIndex, in: content)
        let matches = variableRegex.matches(in: content, range: nsRange)
        var seen = Set<String>()
        var result: [String] = []
        for match in matches {
            guard match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: content) else { continue }
            let name = content[range].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            if seen.insert(name).inserted {
                result.append(name)
            }
        }
        return result
    }

    /// Splits content into plain text and variable segments for syntax-highlighted rendering.
    public static func segments(from content: String) -> [PromptSegment] {
        let nsRange = NSRange(content.startIndex..<content.endIndex, in: content)
        let matches = variableRegex.matches(in: content, range: nsRange)
        guard !matches.isEmpty else {
            return content.isEmpty ? [] : [.text(content)]
        }

        var result: [PromptSegment] = []
        var cursor = content.startIndex

        for match in matches {
            guard let fullRange = Range(match.range(at: 0), in: content),
                  let nameRange = Range(match.range(at: 1), in: content) else { continue }

            if cursor < fullRange.lowerBound {
                result.append(.text(String(content[cursor..<fullRange.lowerBound])))
            }
            let name = content[nameRange].trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                result.append(.variable(name))
            } else {
                result.append(.text(String(content[fullRange])))
            }
            cursor = fullRange.upperBound
        }

        if cursor < content.endIndex {
            result.append(.text(String(content[cursor..<content.endIndex])))
        }
        return result
    }

    /// Replaces `{{variable}}` occurrences using provided values; keeps original token if blank.
    public static func render(content: String, values: [String: String]) -> String {
        let nsRange = NSRange(content.startIndex..<content.endIndex, in: content)
        let matches = variableRegex.matches(in: content, range: nsRange)
        guard !matches.isEmpty else { return content }

        var output = ""
        var cursor = content.startIndex

        for match in matches {
            guard let fullRange = Range(match.range(at: 0), in: content),
                  let nameRange = Range(match.range(at: 1), in: content) else { continue }

            output += content[cursor..<fullRange.lowerBound]
            let name = content[nameRange].trimmingCharacters(in: .whitespacesAndNewlines)
            if let replacement = values[name], !replacement.isEmpty {
                output += replacement
            } else {
                output += content[fullRange]
            }
            cursor = fullRange.upperBound
        }

        output += content[cursor..<content.endIndex]
        return output
    }

    /// Infers a clean, short title from captured text and optional page title.
    public static func inferTitle(from content: String, sourceTitle: String? = nil) -> String {
        let firstLine = content
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty }) ?? ""

        var stripped = firstLine
            .replacingOccurrences(of: #"^[#\-*>\s\d.)]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let quotePairs: [(String, String)] = [("「", "」"), ("『", "』"), ("“", "”"), ("\"", "\""), ("'", "'")]
        for (open, close) in quotePairs {
            if stripped.hasPrefix(open) && stripped.hasSuffix(close) && stripped.count > open.count + close.count {
                stripped = String(stripped.dropFirst(open.count).dropLast(close.count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        if !stripped.isEmpty {
            let maxChars = 24
            if stripped.count <= maxChars {
                return stripped
            }
            let prefix = String(stripped.prefix(maxChars)).trimmingCharacters(in: .whitespacesAndNewlines)
            return prefix + "…"
        }

        if let page = sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !page.isEmpty {
            if page.count <= 26 { return page }
            return String(page.prefix(26)) + "…"
        }

        return "未命名 Prompt"
    }

    /// Filters and ranks prompts cleanly: pinned first (unless searching by stronger title match),
    /// matching all space-separated tokens across title, tags, content, and source.
    public static func filter(
        prompts: [PromptItem],
        query: String,
        selectedTag: String?,
        pinnedOnly: Bool = false
    ) -> [PromptItem] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = trimmedQuery
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        var scored: [(PromptItem, Int)] = []
        scored.reserveCapacity(prompts.count)

        for item in prompts {
            if pinnedOnly && !item.isPinned { continue }
            if let tag = selectedTag, !tag.isEmpty {
                let hasTag = item.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
                if !hasTag { continue }
            }

            if tokens.isEmpty {
                let baseScore = (item.isPinned ? 1_000_000 : 0) + item.usageCount * 10
                scored.append((item, baseScore))
                continue
            }

            let titleLower = item.title.lowercased()
            let contentLower = item.content.lowercased()
            let tagsLower = item.tags.map { $0.lowercased() }
            let sourceLower = [item.sourceDomain, item.sourceTitle, item.sourceApp]
                .compactMap { $0?.lowercased() }
                .joined(separator: " ")

            var totalScore = item.isPinned ? 80 : 0
            var allMatched = true

            for token in tokens {
                var tokenScore = 0
                if titleLower == token {
                    tokenScore += 200
                } else if titleLower.hasPrefix(token) {
                    tokenScore += 140
                } else if titleLower.contains(token) {
                    tokenScore += 100
                }

                if tagsLower.contains(token) {
                    tokenScore += 110
                } else if tagsLower.contains(where: { $0.contains(token) }) {
                    tokenScore += 70
                }

                if contentLower.contains(token) {
                    tokenScore += 45
                }

                if sourceLower.contains(token) {
                    tokenScore += 35
                }

                if tokenScore == 0 {
                    allMatched = false
                    break
                }
                totalScore += tokenScore
            }

            if allMatched {
                totalScore += min(item.usageCount * 4, 40)
                scored.append((item, totalScore))
            }
        }

        return scored
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                if lhs.0.isPinned != rhs.0.isPinned { return lhs.0.isPinned && !rhs.0.isPinned }
                let lhsTime = lhs.0.lastUsedAt ?? lhs.0.updatedAt
                let rhsTime = rhs.0.lastUsedAt ?? rhs.0.updatedAt
                return lhsTime > rhsTime
            }
            .map(\.0)
    }

    /// Collects all unique tags sorted by frequency descending, then alphabetically.
    public static func allTags(from prompts: [PromptItem]) -> [String] {
        var counts: [String: (display: String, count: Int)] = [:]
        for item in prompts {
            for tag in item.tags {
                let key = tag.lowercased()
                if let existing = counts[key] {
                    counts[key] = (existing.display, existing.count + 1)
                } else {
                    counts[key] = (tag, 1)
                }
            }
        }
        return counts.values
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.display.localizedStandardCompare(rhs.display) == .orderedAscending
            }
            .map(\.display)
    }
}
