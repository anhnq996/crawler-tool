import SwiftData
import SwiftUI

public struct MergeDocumentsSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    public let documents: [ScannedDocument]

    @State private var selectedOrderedIDs: [UUID] = []
    @State private var mergedTitle: String = ""
    @State private var embedOCRText = true
    @State private var isMerging = false
    @State private var shareURL: URL? = nil
    @State private var errorMessage: String? = nil

    public init(documents: [ScannedDocument]) {
        self.documents = documents
    }

    private var selectedDocuments: [ScannedDocument] {
        selectedOrderedIDs.compactMap { id in
            documents.first(where: { $0.id == id })
        }
    }

    private var totalSelectedPages: Int {
        selectedDocuments.reduce(0) { $0 + $1.pages.count }
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Merged Output Title", locale: locale)) {
                    TextField(L10n.tr("Merged PDF Title", locale: locale), text: $mergedTitle)
                    Toggle(L10n.tr("Embed searchable OCR text layer", locale: locale), isOn: $embedOCRText)
                }

                Section {
                    ForEach(documents) { doc in
                        let orderIndex = selectedOrderedIDs.firstIndex(of: doc.id)
                        HStack(spacing: 12) {
                            Button {
                                toggleSelection(for: doc.id)
                            } label: {
                                Image(systemName: orderIndex != nil ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(orderIndex != nil ? ThemeColors.brandPrimary : ThemeColors.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                orderIndex != nil
                                    ? L10n.tr("Deselect %@", locale: locale, arguments: [doc.title])
                                    : L10n.tr("Select %@", locale: locale, arguments: [doc.title])
                            )
                            .accessibilityAddTraits(orderIndex != nil ? [.isSelected] : [])

                            VStack(alignment: .leading, spacing: 2) {
                                Text(doc.title)
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("%d page(s)", locale: locale, arguments: [doc.pages.count]))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer()

                            if let idx = orderIndex {
                                Text("#\(idx + 1)")
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                            }
                        }
                    }
                } header: {
                    Text(L10n.tr("Select 2+ Documents in Merge Order", locale: locale))
                } footer: {
                    Text(L10n.tr("Selected: %d document(s) · %d total page(s)", locale: locale, arguments: [selectedDocuments.count, totalSelectedPages]))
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
                        Task { await exportMergedPDF() }
                    } label: {
                        HStack {
                            Spacer()
                            if isMerging {
                                ProgressView().padding(.trailing, 6)
                            }
                            Label(L10n.tr("Export Merged PDF", locale: locale), systemImage: "square.and.arrow.up")
                                .font(AppTypography.sectionHeader)
                            Spacer()
                        }
                    }
                    .disabled(selectedDocuments.count < 2 || totalSelectedPages == 0 || isMerging)

                    Button {
                        saveMergedDocumentInVault()
                    } label: {
                        HStack {
                            Spacer()
                            Label(L10n.tr("Save Merged Copy to Vault", locale: locale), systemImage: "doc.badge.plus")
                                .font(AppTypography.cardTitle)
                            Spacer()
                        }
                    }
                    .disabled(selectedDocuments.count < 2 || totalSelectedPages == 0 || isMerging)
                }
            }
            .navigationTitle(L10n.tr("Merge PDFs", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
            .onAppear {
                if mergedTitle.isEmpty {
                    mergedTitle = L10n.tr("Merged Archive", locale: locale)
                }
            }
            .sheet(isPresented: Binding(
                get: { shareURL != nil },
                set: {
                    if !$0 {
                        if let stale = shareURL {
                            try? FileManager.default.removeItem(at: stale)
                        }
                        shareURL = nil
                    }
                }
            )) {
                if let shareURL {
                    ShareSheet(items: [shareURL])
                }
            }
        }
    }

    private func toggleSelection(for id: UUID) {
        HapticEngine.impact(.light)
        if let idx = selectedOrderedIDs.firstIndex(of: id) {
            selectedOrderedIDs.remove(at: idx)
        } else {
            selectedOrderedIDs.append(id)
        }
    }

    @MainActor
    private func exportMergedPDF() async {
        errorMessage = nil
        isMerging = true
        defer { isMerging = false }

        do {
            let specs = PDFBuilderService.makePageSourceSpecs(for: selectedDocuments)
            let title = ScannedDocument.sanitizeTitle(mergedTitle)
            let data = try await PDFBuilderService.buildPDFData(
                from: specs,
                pageSize: preferences.defaultPageSize,
                dpi: preferences.defaultExportDPI,
                embedSearchableText: embedOCRText,
                documentTitle: title
            )
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("VaultScan-Merged-\(Int(Date().timeIntervalSince1970)).pdf")
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            HapticEngine.success()
            shareURL = url
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func saveMergedDocumentInVault() {
        errorMessage = nil
        let cleanTitle = ScannedDocument.sanitizeTitle(mergedTitle)
        let mergedDoc = ScannedDocument(
            title: cleanTitle,
            notes: L10n.tr("Merged from %d documents", locale: locale, arguments: [selectedDocuments.count]),
            defaultFilter: preferences.defaultFilter,
            isDemo: false
        )
        modelContext.insert(mergedDoc)

        var nextIndex = 0
        for sourceDoc in selectedDocuments {
            for sourcePage in sourceDoc.sortedPages {
                autoreleasepool {
                    guard let rawImage = DocumentStorageService.shared.loadImage(fileName: sourcePage.imageFileName) else {
                        return
                    }
                    let pageID = UUID()
                    guard let saved = try? DocumentStorageService.shared.savePageImage(rawImage, pageID: pageID) else {
                        return
                    }
                    let copiedPage = ScannedPage(
                        id: pageID,
                        pageIndex: nextIndex,
                        imageFileName: saved.imageFileName,
                        thumbnailFileName: saved.thumbnailFileName,
                        filterPreset: sourcePage.filterPreset,
                        rotationDegrees: sourcePage.rotationDegrees,
                        ocrText: sourcePage.ocrText,
                        ocrBlocks: sourcePage.ocrBlocks,
                        ocrUpdatedAt: sourcePage.ocrUpdatedAt,
                        document: mergedDoc
                    )
                    modelContext.insert(copiedPage)
                    mergedDoc.pages.append(copiedPage)
                    nextIndex += 1
                }
            }
        }

        guard nextIndex > 0 else {
            modelContext.delete(mergedDoc)
            try? modelContext.save()
            errorMessage = L10n.tr("Could not encode scanned page image.", locale: locale)
            return
        }

        try? modelContext.save()
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        HapticEngine.success()
        dismiss()
        router.openDocument(mergedDoc.id, pageIndex: 0)
    }
}
