import SwiftData
import SwiftUI

public struct OCRSearchView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\ScannedDocument.updatedAt, order: .reverse)])
    private var documents: [ScannedDocument]

    @State private var query: String = ""
    @State private var isBatchRunning = false
    @State private var batchProgress: Double = 0
    @State private var batchStatusText: String? = nil
    @State private var copiedResultID: String? = nil

    public init() {}

    private var totalPagesCount: Int {
        documents.reduce(0) { $0 + $1.pages.count }
    }

    private var indexedPagesCount: Int {
        documents.reduce(0) { $0 + $1.ocrIndexedPageCount }
    }

    private var unindexedPages: [(document: ScannedDocument, page: ScannedPage)] {
        var list: [(ScannedDocument, ScannedPage)] = []
        for doc in documents {
            for page in doc.sortedPages where !page.hasOCRText {
                list.append((doc, page))
            }
        }
        return list
    }

    private var searchResults: [OCRSearchResult] {
        OCRTextIndexer.search(query: query, in: documents)
    }

    private let suggestedQueries = ["Invoice", "Total", "Lease", "Receipt", "Tax"]

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                indexTelemetryCard

                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    suggestionsAndIndexedPreview
                } else if searchResults.isEmpty {
                    emptySearchResultsView
                } else {
                    resultsListView
                }
            }
            .background(ThemeColors.appBackground.ignoresSafeArea())
            .navigationTitle(L10n.tr("OCR Search", locale: locale))
            .searchable(text: $query, prompt: L10n.tr("Search inside scanned PDFs & receipts", locale: locale))
        }
    }

    private var indexTelemetryCard: some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(
                        L10n.tr("%d of %d pages indexed offline", locale: locale, arguments: [indexedPagesCount, totalPagesCount]),
                        systemImage: "text.viewfinder"
                    )
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)

                    Spacer()

                    OfflineBadgePill(text: L10n.tr("On-Device", locale: locale))
                }

                if isBatchRunning {
                    ProgressView(value: batchProgress)
                        .tint(ThemeColors.amberSeal)
                }

                if let batchStatusText {
                    Text(batchStatusText)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.emeraldOffline)
                }

                if !unindexedPages.isEmpty {
                    Button {
                        if storeManager.canRunBatchOCR() {
                            Task { await runBatchOCR() }
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: storeManager.canRunBatchOCR() ? "sparkles" : "lock.fill")
                                .accessibilityHidden(true)
                            Text(L10n.tr("Run Batch OCR on %d Remaining Page(s)", locale: locale, arguments: [unindexedPages.count]))
                            if !storeManager.canRunBatchOCR() {
                                Text(L10n.tr("PRO", locale: locale))
                                    .font(AppTypography.badge)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.white.opacity(0.22), in: Capsule())
                            }
                        }
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .disabled(isBatchRunning)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var suggestionsAndIndexedPreview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr("Quick OCR Searches", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(suggestedQueries, id: \.self) { term in
                                Button {
                                    HapticEngine.impact(.light)
                                    query = term
                                } label: {
                                    Label(term, systemImage: "magnifyingglass")
                                        .font(AppTypography.caption.weight(.semibold))
                                        .foregroundStyle(ThemeColors.brandPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(ThemeColors.brandPrimary.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("Recently Indexed Documents", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)

                    let indexedDocs = documents.filter(\.hasOCRText)
                    if indexedDocs.isEmpty {
                        CardSurface {
                            Text(L10n.tr("No OCR text indexed yet. Scan a document or load sample docs to search offline.", locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    } else {
                        ForEach(indexedDocs) { doc in
                            Button {
                                router.openDocument(doc.id, pageIndex: 0)
                            } label: {
                                CardSurface(padding: 14, cornerRadius: 16) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(doc.title)
                                                .font(AppTypography.cardTitle)
                                                .foregroundStyle(ThemeColors.textPrimary)
                                            Spacer()
                                            Text(L10n.tr("%d chars", locale: locale, arguments: [doc.totalOCRCharacterCount]))
                                                .font(AppTypography.monoMetadata)
                                                .foregroundStyle(ThemeColors.amberSeal)
                                        }
                                        if let preview = doc.sortedPages.first(where: \.hasOCRText)?.ocrText {
                                            Text(OCRTextIndexer.extractSnippet(from: preview, query: "", maxLength: 130))
                                                .font(AppTypography.caption)
                                                .foregroundStyle(ThemeColors.textSecondary)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private var emptySearchResultsView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "doc.text.magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(ThemeColors.textSecondary)
                .accessibilityHidden(true)
            Text(L10n.tr("No Matches for \"%@\"", locale: locale, arguments: [query]))
                .font(AppTypography.sectionHeader)
            Text(L10n.tr("Searches run offline across titles, tags, and Vision OCR text.", locale: locale))
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Spacer()
        }
    }

    private var resultsListView: some View {
        List {
            ForEach(searchResults) { result in
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        router.openDocument(result.documentID, pageIndex: result.pageIndex)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(result.documentTitle)
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                Text(L10n.tr("Page %d", locale: locale, arguments: [result.pageIndex + 1]))
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.amberSeal)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(ThemeColors.amberSeal.opacity(0.14), in: Capsule())
                            }

                            highlightedSnippetText(result.snippet, query: result.matchedTerm)
                                .font(AppTypography.caption)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(.plain)

                    HStack {
                        if !result.folderName.isEmpty {
                            Text(result.folderName)
                                .font(AppTypography.badge)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Spacer()

                        Button {
                            copyPageOrSnippet(for: result)
                        } label: {
                            Label(
                                copiedResultID == result.id ? L10n.tr("Copied", locale: locale) : L10n.tr("Copy Text", locale: locale),
                                systemImage: copiedResultID == result.id ? "checkmark" : "doc.on.doc"
                            )
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func highlightedSnippetText(_ snippet: String, query: String) -> Text {
        let tokens = OCRTextIndexer.normalize(query)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else {
            return Text(snippet).foregroundColor(ThemeColors.textSecondary)
        }

        var attributed = AttributedString(snippet)
        attributed.foregroundColor = ThemeColors.textSecondary

        for token in tokens {
            var searchStart = attributed.startIndex
            while searchStart < attributed.endIndex,
                  let range = attributed[searchStart..<attributed.endIndex].range(
                    of: token,
                    options: [.caseInsensitive, .diacriticInsensitive]
                  ) {
                attributed[range].foregroundColor = ThemeColors.amberSeal
                attributed[range].font = .caption.weight(.bold)
                searchStart = range.upperBound
            }
        }

        return Text(attributed)
    }

    private func copyPageOrSnippet(for result: OCRSearchResult) {
        if let doc = documents.first(where: { $0.id == result.documentID }),
           let page = doc.sortedPages.first(where: { $0.id == result.pageID }),
           page.hasOCRText {
            PasteboardHelper.copy(page.ocrText)
        } else {
            PasteboardHelper.copy(result.snippet)
        }
        HapticEngine.success()
        copiedResultID = result.id
    }

    @MainActor
    private func runBatchOCR() async {
        let pending = unindexedPages
        guard !pending.isEmpty else { return }

        isBatchRunning = true
        batchProgress = 0
        batchStatusText = nil
        defer { isBatchRunning = false }

        var processedCount = 0
        for (idx, item) in pending.enumerated() {
            if let ocr = try? await VisionOCRService.recognizeText(
                imageFileName: item.page.imageFileName,
                filterPreset: item.page.filterPreset,
                rotationDegrees: item.page.rotationDegrees
            ) {
                item.page.ocrText = ocr.fullText
                item.page.ocrBlocks = ocr.blocks
                item.page.ocrUpdatedAt = Date()
                item.document.updatedAt = Date()
                processedCount += 1
            }
            batchProgress = Double(idx + 1) / Double(pending.count)
        }

        try? modelContext.save()
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        HapticEngine.success()
        batchStatusText = L10n.tr("Indexed %d page(s) offline.", locale: locale, arguments: [processedCount])
    }
}
