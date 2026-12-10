import Foundation
import PDFKit
#if canImport(UIKit)
import UIKit
#endif

public struct ImportedScriptDraft: Equatable, Sendable {
    public let title: String
    public let bodyText: String
    public let sourceExtension: String

    public init(title: String, bodyText: String, sourceExtension: String) {
        self.title = title
        self.bodyText = bodyText
        self.sourceExtension = sourceExtension
    }
}

public enum ScriptImportError: Error, LocalizedError, Equatable {
    case unsupportedFileType(String)
    case unreadableFile
    case emptyScriptContent
    case emptyOrScannedPDF

    public var errorDescription: String? {
        switch self {
        case .unsupportedFileType(let ext):
            return L10n.tr("Unsupported file format (.%@). Please choose a .txt, .md, .rtf, or .pdf script.", ext)
        case .unreadableFile:
            return L10n.tr("Could not read the selected file from this device.")
        case .emptyScriptContent:
            return L10n.tr("The selected file does not contain any readable script text.")
        case .emptyOrScannedPDF:
            return L10n.tr("No selectable text was found in this PDF. Scanned image-only PDFs cannot be parsed offline.")
        }
    }
}

public enum ScriptImportParser {
    public static let supportedExtensions: Set<String> = ["txt", "text", "md", "markdown", "rtf", "pdf"]

    public static func importScript(from url: URL) throws -> ImportedScriptDraft {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let ext = url.pathExtension.lowercased()
        guard supportedExtensions.contains(ext) else {
            throw ScriptImportError.unsupportedFileType(ext.isEmpty ? "unknown" : ext)
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ScriptImportError.unreadableFile
        }

        let fallbackTitle = cleanFilenameTitle(url)
        return try parse(data: data, fileExtension: ext, fallbackTitle: fallbackTitle)
    }

    public static func parse(
        data: Data,
        fileExtension: String,
        fallbackTitle: String = ""
    ) throws -> ImportedScriptDraft {
        let ext = fileExtension.lowercased()
        guard supportedExtensions.contains(ext) else {
            throw ScriptImportError.unsupportedFileType(ext.isEmpty ? "unknown" : ext)
        }

        let rawTitle = fallbackTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        switch ext {
        case "txt", "text":
            let text = try decodePlainText(data)
            let cleaned = normalizeBody(text)
            guard !cleaned.isEmpty else { throw ScriptImportError.emptyScriptContent }
            let resolvedTitle = rawTitle.isEmpty ? inferTitle(from: cleaned) : rawTitle
            return ImportedScriptDraft(title: resolvedTitle, bodyText: cleaned, sourceExtension: ext)

        case "md", "markdown":
            let text = try decodePlainText(data)
            let (mdTitle, body) = parseMarkdown(text)
            let cleaned = normalizeBody(body)
            guard !cleaned.isEmpty else { throw ScriptImportError.emptyScriptContent }
            let resolvedTitle = rawTitle.isEmpty ? (mdTitle ?? inferTitle(from: cleaned)) : (mdTitle ?? rawTitle)
            return ImportedScriptDraft(title: resolvedTitle, bodyText: cleaned, sourceExtension: ext)

        case "rtf":
            let text = try extractRTFText(from: data)
            let cleaned = normalizeBody(text)
            guard !cleaned.isEmpty else { throw ScriptImportError.emptyScriptContent }
            let resolvedTitle = rawTitle.isEmpty ? inferTitle(from: cleaned) : rawTitle
            return ImportedScriptDraft(title: resolvedTitle, bodyText: cleaned, sourceExtension: ext)

        case "pdf":
            let text = try extractPDFText(from: data)
            let cleaned = normalizeBody(text)
            guard !cleaned.isEmpty else { throw ScriptImportError.emptyOrScannedPDF }
            let resolvedTitle = rawTitle.isEmpty ? inferTitle(from: cleaned) : rawTitle
            return ImportedScriptDraft(title: resolvedTitle, bodyText: cleaned, sourceExtension: ext)

        default:
            throw ScriptImportError.unsupportedFileType(ext)
        }
    }

    private static func decodePlainText(_ data: Data) throws -> String {
        guard !data.isEmpty else { throw ScriptImportError.emptyScriptContent }
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        if let utf16 = String(data: data, encoding: .utf16) {
            return utf16
        }
        if let latin1 = String(data: data, encoding: .isoLatin1) {
            return latin1
        }
        throw ScriptImportError.unreadableFile
    }

    private static func parseMarkdown(_ raw: String) -> (title: String?, body: String) {
        let normalizedNewlines = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var lines = normalizedNewlines.components(separatedBy: "\n")

        // Strip optional YAML frontmatter block
        if lines.first?.trimmingCharacters(in: .whitespaces) == "---" {
            if let closingIndex = lines.dropFirst().firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "---" }) {
                lines = Array(lines[(closingIndex + 1)...])
            }
        }

        var extractedTitle: String? = nil
        var bodyLines: [String] = []
        bodyLines.reserveCapacity(lines.count)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if extractedTitle == nil, trimmed.hasPrefix("# ") {
                let candidate = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty {
                    extractedTitle = candidate
                    continue
                }
            }
            var cleanLine = line
            if trimmed.hasPrefix("#") {
                cleanLine = trimmed.drop(while: { $0 == "#" || $0 == " " }).description
            }
            cleanLine = cleanLine
                .replacingOccurrences(of: "**", with: "")
                .replacingOccurrences(of: "__", with: "")
            bodyLines.append(cleanLine)
        }

        return (extractedTitle, bodyLines.joined(separator: "\n"))
    }

    private static func extractRTFText(from data: Data) throws -> String {
        guard !data.isEmpty else { throw ScriptImportError.emptyScriptContent }
        do {
            let attributed = try NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil
            )
            return attributed.string
        } catch {
            throw ScriptImportError.unreadableFile
        }
    }

    private static func extractPDFText(from data: Data) throws -> String {
        guard !data.isEmpty, let document = PDFDocument(data: data) else {
            throw ScriptImportError.emptyOrScannedPDF
        }
        var pages: [String] = []
        pages.reserveCapacity(document.pageCount)

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex),
                  let pageText = page.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !pageText.isEmpty else {
                continue
            }
            pages.append(pageText)
        }

        guard !pages.isEmpty else {
            throw ScriptImportError.emptyOrScannedPDF
        }
        return pages.joined(separator: "\n\n")
    }

    private static func normalizeBody(_ raw: String) -> String {
        let unified = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = unified.components(separatedBy: "\n")
            .map { $0.replacingOccurrences(of: "\t", with: " ").trimmingCharacters(in: .whitespaces) }

        var collapsed: [String] = []
        var blankRun = 0
        for line in lines {
            if line.isEmpty {
                blankRun += 1
                if blankRun <= 1 && !collapsed.isEmpty {
                    collapsed.append("")
                }
            } else {
                blankRun = 0
                collapsed.append(line)
            }
        }
        return collapsed.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func cleanFilenameTitle(_ url: URL) -> String {
        url.deletingPathExtension()
            .lastPathComponent
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func inferTitle(from body: String) -> String {
        let firstLine = body.components(separatedBy: "\n").first ?? ""
        let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return L10n.tr("Imported Script")
        }
        if trimmed.count <= 48 {
            return trimmed
        }
        let endIdx = trimmed.index(trimmed.startIndex, offsetBy: 48)
        return String(trimmed[..<endIdx]).trimmingCharacters(in: .whitespaces) + "..."
    }
}
