import Foundation

public enum OCRTextIndexer {
    public static func normalize(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .replacingOccurrences(of: "đ", with: "d")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func search(
        query: String,
        in documents: [ScannedDocument]
    ) -> [OCRSearchResult] {
        let normalizedQuery = normalize(query)
        guard !normalizedQuery.isEmpty else { return [] }

        let tokens = normalizedQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return [] }

        var results: [OCRSearchResult] = []

        for doc in documents {
            let normalizedTitle = normalize(doc.title)
            let normalizedTags = normalize(doc.tags.joined(separator: " "))
            let normalizedNotes = normalize(doc.notes)
            let folderName = doc.folder?.name ?? ""

            var metaScore = 0
            if normalizedTitle.contains(normalizedQuery) {
                metaScore += 120
            }
            if normalizedTags.contains(normalizedQuery) {
                metaScore += 80
            }
            if normalizedNotes.contains(normalizedQuery) {
                metaScore += 40
            }
            for token in tokens {
                if normalizedTitle.contains(token) { metaScore += 35 }
                if normalizedTags.contains(token) { metaScore += 25 }
                if normalizedNotes.contains(token) { metaScore += 15 }
            }

            var matchedAnyPage = false
            for page in doc.sortedPages {
                let rawOCR = page.ocrText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawOCR.isEmpty else { continue }

                let normalizedOCR = normalize(rawOCR)
                var occurrences = 0
                if normalizedOCR.contains(normalizedQuery) {
                    occurrences += countOccurrences(of: normalizedQuery, in: normalizedOCR)
                }
                for token in tokens {
                    occurrences += countOccurrences(of: token, in: normalizedOCR)
                }

                guard occurrences > 0 else { continue }
                matchedAnyPage = true

                let pageScore = metaScore
                    + (normalizedOCR.contains(normalizedQuery) ? 70 : 0)
                    + occurrences * 18

                let snippet = extractSnippet(from: rawOCR, query: query, maxLength: 140)
                results.append(
                    OCRSearchResult(
                        id: "\(doc.id.uuidString)-\(page.id.uuidString)",
                        documentID: doc.id,
                        pageID: page.id,
                        pageIndex: page.pageIndex,
                        documentTitle: doc.title,
                        folderName: folderName,
                        snippet: snippet,
                        matchedTerm: query.trimmingCharacters(in: .whitespacesAndNewlines),
                        score: pageScore,
                        matchCount: occurrences,
                        updatedAt: doc.updatedAt
                    )
                )
            }

            if !matchedAnyPage && metaScore > 0 {
                let fallbackSnippet: String
                if !doc.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    fallbackSnippet = extractSnippet(from: doc.notes, query: query, maxLength: 140)
                } else if !doc.tags.isEmpty {
                    fallbackSnippet = doc.tags.joined(separator: " · ")
                } else {
                    fallbackSnippet = L10n.tr("%d page(s)", doc.pages.count)
                }

                results.append(
                    OCRSearchResult(
                        id: "\(doc.id.uuidString)-meta",
                        documentID: doc.id,
                        pageID: doc.sortedPages.first?.id,
                        pageIndex: 0,
                        documentTitle: doc.title,
                        folderName: folderName,
                        snippet: fallbackSnippet,
                        matchedTerm: query.trimmingCharacters(in: .whitespacesAndNewlines),
                        score: metaScore,
                        matchCount: 1,
                        updatedAt: doc.updatedAt
                    )
                )
            }
        }

        return results.sorted {
            if $0.score != $1.score {
                return $0.score > $1.score
            }
            if $0.updatedAt != $1.updatedAt {
                return $0.updatedAt > $1.updatedAt
            }
            return $0.pageIndex < $1.pageIndex
        }
    }

    public static func documentMatchesQuery(_ doc: ScannedDocument, query: String) -> Bool {
        let normalizedQuery = normalize(query)
        guard !normalizedQuery.isEmpty else { return true }

        let tokens = normalizedQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return true }

        let haystack = normalize(
            ([doc.title, doc.notes, doc.folder?.name ?? ""]
             + doc.tags
             + doc.pages.map(\.ocrText)).joined(separator: "\n")
        )
        return tokens.allSatisfy { haystack.contains($0) }
    }

    public static func extractSnippet(from text: String, query: String, maxLength: Int = 140) -> String {
        let singleLine = text
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !singleLine.isEmpty else { return "" }
        guard singleLine.count > maxLength else { return singleLine }

        let normalizedText = normalize(singleLine)
        let normalizedQuery = normalize(query)
        let tokens = normalizedQuery.split(whereSeparator: \.isWhitespace).map(String.init)

        var matchDistance = 0
        if !normalizedQuery.isEmpty, let range = normalizedText.range(of: normalizedQuery) {
            matchDistance = normalizedText.distance(from: normalizedText.startIndex, to: range.lowerBound)
        } else if let firstToken = tokens.first, let range = normalizedText.range(of: firstToken) {
            matchDistance = normalizedText.distance(from: normalizedText.startIndex, to: range.lowerBound)
        }

        let halfWindow = max(20, maxLength / 2)
        let totalCount = singleLine.count
        let startOffset = max(0, min(totalCount - maxLength, matchDistance - halfWindow / 2))
        let endOffset = min(totalCount, startOffset + maxLength)

        let startIdx = singleLine.index(singleLine.startIndex, offsetBy: startOffset)
        let endIdx = singleLine.index(singleLine.startIndex, offsetBy: endOffset)
        var slice = String(singleLine[startIdx..<endIdx]).trimmingCharacters(in: .whitespaces)
        if startOffset > 0 {
            slice = "…" + slice
        }
        if endOffset < totalCount {
            slice += "…"
        }
        return slice
    }

    public static func countOccurrences(of needle: String, in haystack: String) -> Int {
        guard !needle.isEmpty, !haystack.isEmpty else { return 0 }
        var count = 0
        var searchRange = haystack.startIndex..<haystack.endIndex
        while let found = haystack.range(of: needle, range: searchRange) {
            count += 1
            searchRange = found.upperBound..<haystack.endIndex
        }
        return count
    }
}
