import SwiftData
import SwiftUI
import UIKit

public struct ExportOptionsSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    public let documents: [ScannedDocument]
    public let exportBaseTitle: String

    @State private var selectedFormat: ExportFormat = .standardPDF
    @State private var pageSize: PDFPageSize = .a4
    @State private var exportDPI: PDFExportDPI = .balanced150
    @State private var pdfPassword: String = ""
    @State private var confirmPassword: String = ""
    @State private var includeOCRInEncryptedPDF = true
    @State private var isExporting = false
    @State private var errorMessage: String? = nil
    @State private var shareURLs: [URL] = []

    public init(documents: [ScannedDocument], exportBaseTitle: String) {
        self.documents = documents
        self.exportBaseTitle = exportBaseTitle
    }

    private var totalPagesCount: Int {
        documents.reduce(0) { $0 + $1.pages.count }
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(ThemeColors.emeraldOffline)
                            .accessibilityHidden(true)
                        Text(L10n.tr("Zero watermarks on every export · Processed 100% offline.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Section(L10n.tr("Export Format", locale: locale)) {
                    ForEach(ExportFormat.allCases) { format in
                        let locked = format.requiresPro && !storeManager.isPro
                        Button {
                            if locked {
                                router.pendingPaywallAfterSheetDismiss = true
                                dismiss()
                            } else {
                                HapticEngine.impact(.light)
                                if format != .passwordPDF {
                                    pdfPassword = ""
                                    confirmPassword = ""
                                }
                                selectedFormat = format
                                errorMessage = nil
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: format.sfSymbol)
                                    .font(.title3)
                                    .foregroundStyle(selectedFormat == format ? ThemeColors.brandPrimary : ThemeColors.textSecondary)
                                    .frame(width: 28)
                                    .accessibilityHidden(true)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(L10n.tr(format.localizedTitleKey, locale: locale))
                                            .font(AppTypography.cardTitle)
                                            .foregroundStyle(ThemeColors.textPrimary)
                                        if locked {
                                            Text(L10n.tr("PRO", locale: locale))
                                                .font(AppTypography.badge)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(ThemeColors.brandPrimary.opacity(0.15), in: Capsule())
                                                .foregroundStyle(ThemeColors.brandPrimary)
                                        }
                                    }
                                    Text(L10n.tr(format.localizedSubtitleKey, locale: locale))
                                        .font(AppTypography.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }

                                Spacer()

                                if selectedFormat == format && !locked {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(ThemeColors.brandPrimary)
                                        .accessibilityHidden(true)
                                } else if locked {
                                    Image(systemName: "lock.fill")
                                        .foregroundStyle(ThemeColors.textSecondary)
                                        .accessibilityHidden(true)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedFormat == format && !locked ? [.isSelected] : [])
                    }
                }

                if selectedFormat == .standardPDF || selectedFormat == .searchablePDF || selectedFormat == .passwordPDF {
                    Section(L10n.tr("PDF Layout & Quality", locale: locale)) {
                        Picker(L10n.tr("Page Size", locale: locale), selection: $pageSize) {
                            ForEach(PDFPageSize.allCases) { size in
                                Text(size.localizedTitle(locale: locale)).tag(size)
                            }
                        }

                        Picker(L10n.tr("Resolution", locale: locale), selection: $exportDPI) {
                            ForEach(PDFExportDPI.allCases) { dpi in
                                Text(dpi.localizedTitle(locale: locale)).tag(dpi)
                            }
                        }
                    }
                }

                if selectedFormat == .passwordPDF {
                    Section(L10n.tr("PDF Password Protection", locale: locale)) {
                        SecureField(L10n.tr("Enter PDF password", locale: locale), text: $pdfPassword)
                        SecureField(L10n.tr("Confirm password", locale: locale), text: $confirmPassword)
                        Toggle(L10n.tr("Also embed searchable OCR text layer", locale: locale), isOn: $includeOCRInEncryptedPDF)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.crimsonAlert)
                    }
                }

                Section {
                    Button {
                        Task {
                            await runExport()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if isExporting {
                                ProgressView()
                                    .padding(.trailing, 8)
                                Text(L10n.tr("Generating Export…", locale: locale))
                            } else {
                                Label(
                                    L10n.tr("Export %d Page(s)", locale: locale, arguments: [totalPagesCount]),
                                    systemImage: "square.and.arrow.up"
                                )
                            }
                            Spacer()
                        }
                        .font(AppTypography.sectionHeader)
                    }
                    .disabled(isExporting || totalPagesCount == 0)
                }
            }
            .navigationTitle(L10n.tr("Export Document", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
            .onAppear {
                pageSize = preferences.defaultPageSize
                exportDPI = preferences.defaultExportDPI
            }
            .sheet(isPresented: Binding(
                get: { !shareURLs.isEmpty },
                set: {
                    if !$0 {
                        cleanupTempFiles(shareURLs)
                        shareURLs = []
                    }
                }
            )) {
                ShareSheet(items: shareURLs)
            }
        }
    }

    private func runExport() async {
        errorMessage = nil

        if selectedFormat == .passwordPDF {
            let trimmed = pdfPassword.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                errorMessage = L10n.tr("Please enter a password to encrypt the PDF.", locale: locale)
                return
            }
            guard trimmed == confirmPassword.trimmingCharacters(in: .whitespacesAndNewlines) else {
                errorMessage = L10n.tr("Passwords do not match.", locale: locale)
                return
            }
        }

        isExporting = true
        defer { isExporting = false }

        let safeBase = sanitizedFileName(exportBaseTitle)
        let tempDir = FileManager.default.temporaryDirectory

        do {
            switch selectedFormat {
            case .standardPDF, .searchablePDF, .passwordPDF:
                let shouldEmbedOCR = selectedFormat == .searchablePDF
                    || (selectedFormat == .passwordPDF && includeOCRInEncryptedPDF)

                if shouldEmbedOCR {
                    await ensureOCRForExportIfNeeded()
                }

                let specs = PDFBuilderService.makePageSourceSpecs(for: documents)
                let password = selectedFormat == .passwordPDF ? pdfPassword : nil
                let pdfData = try await PDFBuilderService.buildPDFData(
                    from: specs,
                    pageSize: pageSize,
                    dpi: exportDPI,
                    embedSearchableText: shouldEmbedOCR,
                    documentTitle: exportBaseTitle,
                    userPassword: password,
                    ownerPassword: password
                )
                let url = tempDir.appendingPathComponent("\(safeBase)-\(Int(Date().timeIntervalSince1970)).pdf")
                try pdfData.write(to: url, options: [.atomic, .completeFileProtection])
                if selectedFormat == .passwordPDF {
                    pdfPassword = ""
                    confirmPassword = ""
                }
                HapticEngine.success()
                shareURLs = [url]

            case .plainText:
                let content = buildPlainTextExport()
                let url = tempDir.appendingPathComponent("\(safeBase).txt")
                try content.write(to: url, atomically: true, encoding: .utf8)
                HapticEngine.success()
                shareURLs = [url]

            case .markdown:
                let content = buildMarkdownExport()
                let url = tempDir.appendingPathComponent("\(safeBase).md")
                try content.write(to: url, atomically: true, encoding: .utf8)
                HapticEngine.success()
                shareURLs = [url]

            case .jpegImages:
                let specs = PDFBuilderService.makePageSourceSpecs(for: documents)
                let jpegPayloads = await PDFBuilderService.renderExportJPEGData(from: specs, dpi: exportDPI)
                var urls: [URL] = []
                for (idx, jpgData) in jpegPayloads.enumerated() {
                    let url = tempDir.appendingPathComponent("\(safeBase)-p\(idx + 1).jpg")
                    try jpgData.write(to: url, options: [.atomic, .completeFileProtection])
                    urls.append(url)
                }
                guard !urls.isEmpty else {
                    errorMessage = L10n.tr("Could not render JPEG pages for export.", locale: locale)
                    return
                }
                HapticEngine.success()
                shareURLs = urls
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func ensureOCRForExportIfNeeded() async {
        var didUpdateAny = false
        for doc in documents {
            var docUpdated = false
            for page in doc.sortedPages where page.ocrBlocks.isEmpty {
                if let result = try? await VisionOCRService.recognizeText(
                    imageFileName: page.imageFileName,
                    filterPreset: page.filterPreset,
                    rotationDegrees: page.rotationDegrees
                ) {
                    page.ocrText = result.fullText
                    page.ocrBlocks = result.blocks
                    page.ocrUpdatedAt = Date()
                    docUpdated = true
                    didUpdateAny = true
                }
            }
            if docUpdated {
                doc.updatedAt = Date()
            }
        }
        if didUpdateAny {
            try? modelContext.save()
            VaultSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
    }

    private func buildPlainTextExport() -> String {
        var sections: [String] = []
        for doc in documents {
            var lines: [String] = [doc.title]
            for (idx, page) in doc.sortedPages.enumerated() {
                let text = page.ocrText.trimmingCharacters(in: .whitespacesAndNewlines)
                lines.append("--- \(L10n.tr("Page %d", locale: locale, arguments: [idx + 1])) ---")
                lines.append(text.isEmpty ? L10n.tr("(No OCR text extracted on this page yet)", locale: locale) : text)
            }
            sections.append(lines.joined(separator: "\n"))
        }
        return sections.joined(separator: "\n\n")
    }

    private func buildMarkdownExport() -> String {
        var blocks: [String] = []
        for doc in documents {
            var lines: [String] = ["# \(doc.title)"]
            if !doc.tags.isEmpty {
                lines.append("**\(L10n.tr("Tags", locale: locale)):** \(doc.tags.joined(separator: ", "))")
            }
            if !doc.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                lines.append("> \(doc.notes)")
            }
            for (idx, page) in doc.sortedPages.enumerated() {
                let text = page.ocrText.trimmingCharacters(in: .whitespacesAndNewlines)
                lines.append("## \(L10n.tr("Page %d", locale: locale, arguments: [idx + 1]))")
                lines.append(text.isEmpty ? "_\(L10n.tr("No OCR text extracted on this page yet", locale: locale))_" : text)
            }
            blocks.append(lines.joined(separator: "\n\n"))
        }
        return blocks.joined(separator: "\n\n---\n\n")
    }

    private func sanitizedFileName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let filtered = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let collapsed = String(filtered).trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "-")
        return collapsed.isEmpty ? "VaultScan-Export" : String(collapsed.prefix(48))
    }

    private func cleanupTempFiles(_ urls: [URL]) {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
