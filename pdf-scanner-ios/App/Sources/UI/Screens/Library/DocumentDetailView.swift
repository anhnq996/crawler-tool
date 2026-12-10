import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct DocumentDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    @Bindable public var document: ScannedDocument
    public let initialPageIndex: Int?

    @Query(sort: [SortDescriptor(\ScanFolder.sortOrder), SortDescriptor(\ScanFolder.createdAt)])
    private var folders: [ScanFolder]

    @State private var selectedPageIndex: Int = 0
    @State private var didApplyInitialPage = false

    @State private var showCameraScanner = false
    @State private var showAddPageSheet = false
    @State private var pendingFallbackAction: ScannerSourceAction? = nil
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showFileImporter = false

    @State private var showOCRSheet = false
    @State private var showSignatureSheet = false
    @State private var showExportSheet = false
    @State private var showMetadataSheet = false
    @State private var showDeletePageConfirm = false
    @State private var statusBanner: String? = nil
    @State private var isProcessingOCR = false

    public init(document: ScannedDocument, initialPageIndex: Int? = nil) {
        self.document = document
        self.initialPageIndex = initialPageIndex
    }

    private var orderedPages: [ScannedPage] {
        document.sortedPages
    }

    private var activePage: ScannedPage? {
        guard !orderedPages.isEmpty else { return nil }
        let clamped = max(0, min(orderedPages.count - 1, selectedPageIndex))
        return orderedPages[clamped]
    }

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerMetadataBar

                if orderedPages.isEmpty {
                    emptyPagesView
                } else {
                    TabView(selection: $selectedPageIndex) {
                        ForEach(Array(orderedPages.enumerated()), id: \.element.id) { idx, page in
                            ProcessedPagePreviewView(
                                imageFileName: page.imageFileName,
                                filterPreset: page.filterPreset,
                                rotationDegrees: page.rotationDegrees,
                                signatureImageFileName: page.signatureImageFileName,
                                signatureRect: page.signatureRect
                            )
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .tag(idx)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(maxHeight: .infinity)

                    if let statusBanner {
                        Text(statusBanner)
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.emeraldOffline)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 4)
                    }

                    if orderedPages.count > 1 {
                        thumbnailStrip
                    }

                    filterSelectionBar
                    bottomActionBar
                }
            }
        }
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    HapticEngine.impact(.light)
                    document.isFavorite.toggle()
                    document.updatedAt = Date()
                    try? modelContext.save()
                } label: {
                    Image(systemName: document.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(document.isFavorite ? ThemeColors.amberSeal : ThemeColors.textSecondary)
                }
                .accessibilityLabel(document.isFavorite ? L10n.tr("Remove Favorite", locale: locale) : L10n.tr("Mark Favorite", locale: locale))

                Button {
                    showMetadataSheet = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel(L10n.tr("Document Info", locale: locale))

                Button {
                    showExportSheet = true
                } label: {
                    Label(L10n.tr("Export", locale: locale), systemImage: "square.and.arrow.up")
                }
                .disabled(orderedPages.isEmpty)
            }
        }
        .onAppear {
            if !didApplyInitialPage {
                didApplyInitialPage = true
                if let initialPageIndex, initialPageIndex >= 0, initialPageIndex < orderedPages.count {
                    selectedPageIndex = initialPageIndex
                }
            }
        }
        .onChange(of: orderedPages.count) { _, newCount in
            if newCount > 0 && selectedPageIndex >= newCount {
                selectedPageIndex = newCount - 1
            }
        }
        .fullScreenCover(isPresented: $showCameraScanner) {
            DocumentCameraScannerView(
                onScanCompleted: { images in
                    showCameraScanner = false
                    Task {
                        await appendScannedImages(images)
                    }
                },
                onCancel: {
                    showCameraScanner = false
                },
                onError: { error in
                    showCameraScanner = false
                    statusBanner = error.localizedDescription
                }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showAddPageSheet, onDismiss: handlePendingFallbackAction) {
            ScannerFallbackSheetView(
                canUseCamera: DocumentCameraScannerView.isCameraScannerSupported,
                onSelectAction: { action in
                    pendingFallbackAction = action
                }
            )
        }
        .photosPicker(
            isPresented: $showPhotoPicker,
            selection: $selectedPhotoItems,
            maxSelectionCount: 10,
            matching: .images
        )
        .onChange(of: selectedPhotoItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            Task {
                let images = await DocumentImportHelper.imagesFromPhotoPickerItems(newItems)
                selectedPhotoItems = []
                await appendScannedImages(images)
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.pdf, .image],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                Task {
                    let images = await Task.detached(priority: .userInitiated) {
                        DocumentImportHelper.imagesFromFileURLs(urls)
                    }.value
                    await appendScannedImages(images)
                }
            case .failure(let error):
                statusBanner = error.localizedDescription
            }
        }
        .sheet(isPresented: $showOCRSheet, onDismiss: handlePendingPaywallAfterDismiss) {
            if let page = activePage {
                OCRTextSheetView(
                    page: page,
                    pageNumber: selectedPageIndex + 1,
                    isProcessingOCR: $isProcessingOCR,
                    onRunOCR: {
                        await runOCROnActivePage()
                    },
                    onSaveText: { updatedText in
                        page.ocrText = updatedText
                        page.ocrUpdatedAt = Date()
                        document.updatedAt = Date()
                        try? modelContext.save()
                        syncWidgets()
                    }
                )
            }
        }
        .sheet(isPresented: $showSignatureSheet) {
            if let page = activePage {
                SignaturePadSheetView(
                    hasExistingSignatureOnPage: page.hasSignature,
                    onApplySignature: { sigFileName, rect in
                        page.signatureImageFileName = sigFileName
                        page.signatureRect = rect
                        document.updatedAt = Date()
                        try? modelContext.save()
                        statusBanner = L10n.tr("Signature stamped onto page %d.", locale: locale, arguments: [selectedPageIndex + 1])
                    },
                    onRemoveSignature: {
                        if let existing = page.signatureImageFileName,
                           existing != preferences.savedSignatureFileName {
                            DocumentStorageService.shared.deleteFile(fileName: existing)
                        }
                        page.signatureImageFileName = nil
                        page.signatureRect = nil
                        document.updatedAt = Date()
                        try? modelContext.save()
                    }
                )
            }
        }
        .sheet(isPresented: $showExportSheet, onDismiss: handlePendingPaywallAfterDismiss) {
            ExportOptionsSheetView(documents: [document], exportBaseTitle: document.title)
        }
        .sheet(isPresented: $showMetadataSheet) {
            DocumentMetadataEditorSheet(document: document, folders: folders) {
                syncWidgets()
            }
        }
        .alert(L10n.tr("Delete Page %d?", locale: locale, arguments: [selectedPageIndex + 1]), isPresented: $showDeletePageConfirm) {
            Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                deleteActivePage()
            }
            Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
        } message: {
            Text(L10n.tr("This permanently removes the selected scanned page from this device.", locale: locale))
        }
    }

    private var headerMetadataBar: some View {
        HStack(spacing: 10) {
            if let folder = document.folder {
                Label(folder.name, systemImage: folder.iconName)
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.fromHex(folder.colorHex))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(ThemeColors.fromHex(folder.colorHex).opacity(0.14), in: Capsule())
            }

            Text(L10n.tr("Page %d of %d", locale: locale, arguments: [max(1, selectedPageIndex + 1), max(1, orderedPages.count)]))
                .font(AppTypography.monoMetadata)
                .foregroundStyle(ThemeColors.textSecondary)

            Spacer()

            if let page = activePage, page.hasOCRText {
                Label(L10n.tr("OCR Ready", locale: locale), systemImage: "text.viewfinder")
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.amberSeal)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ThemeColors.amberSeal.opacity(0.14), in: Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var emptyPagesView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "doc.badge.plus")
                .font(.largeTitle)
                .foregroundStyle(ThemeColors.textSecondary)
                .accessibilityHidden(true)
            Text(L10n.tr("This document has no pages yet.", locale: locale))
                .font(AppTypography.sectionHeader)
            Button {
                openAddPageFlow()
            } label: {
                Label(L10n.tr("Add Page", locale: locale), systemImage: "plus")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(ThemeColors.brandPrimary, in: Capsule())
            }
            Spacer()
        }
    }

    private var thumbnailStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(orderedPages.enumerated()), id: \.element.id) { idx, page in
                    Button {
                        HapticEngine.impact(.light)
                        if reduceMotion {
                            selectedPageIndex = idx
                        } else {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedPageIndex = idx
                            }
                        }
                    } label: {
                        ZStack(alignment: .bottomTrailing) {
                            PageThumbnailView(
                                fileName: page.thumbnailFileName,
                                filterPreset: page.filterPreset,
                                rotationDegrees: page.rotationDegrees
                            )
                            .frame(width: 44, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(
                                        idx == selectedPageIndex ? ThemeColors.brandPrimary : ThemeColors.subtleBorder,
                                        lineWidth: idx == selectedPageIndex ? 2.5 : 1
                                    )
                            )

                            Text("\(idx + 1)")
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.black.opacity(0.65), in: Capsule())
                                .padding(2)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr("Page %d", locale: locale, arguments: [idx + 1]))
                    .accessibilityAddTraits(idx == selectedPageIndex ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    private var filterSelectionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ScanFilterPreset.allCases) { preset in
                    let isSelected = activePage?.filterPreset == preset
                    Button {
                        guard let page = activePage else { return }
                        HapticEngine.impact(.light)
                        page.filterPreset = preset
                        document.defaultFilter = preset
                        document.updatedAt = Date()
                        try? modelContext.save()
                    } label: {
                        Label(preset.shortLabel(locale: locale), systemImage: preset.sfSymbol)
                            .font(AppTypography.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                isSelected ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }

                if orderedPages.count > 1, let activePreset = activePage?.filterPreset {
                    Button {
                        HapticEngine.success()
                        for page in orderedPages {
                            page.filterPreset = activePreset
                        }
                        document.defaultFilter = activePreset
                        document.updatedAt = Date()
                        try? modelContext.save()
                        statusBanner = L10n.tr("Applied %@ to all %d pages.", locale: locale, arguments: [activePreset.shortLabel(locale: locale), orderedPages.count])
                    } label: {
                        Text(L10n.tr("Apply All", locale: locale))
                            .font(AppTypography.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(ThemeColors.brandPrimary.opacity(0.12), in: Capsule())
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    private var bottomActionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                actionButton(title: L10n.tr("Add Page", locale: locale), symbol: "plus.rectangle.on.rectangle") {
                    openAddPageFlow()
                }

                actionButton(title: L10n.tr("Rotate", locale: locale), symbol: "rotate.right") {
                    guard let page = activePage else { return }
                    HapticEngine.impact(.light)
                    page.rotateClockwise90()
                    document.updatedAt = Date()
                    try? modelContext.save()
                }

                actionButton(title: L10n.tr("OCR Text", locale: locale), symbol: "doc.text.viewfinder") {
                    showOCRSheet = true
                }

                actionButton(
                    title: L10n.tr("Sign", locale: locale),
                    symbol: "signature",
                    showProBadge: !storeManager.canUseSignatureStamp()
                ) {
                    if storeManager.canUseSignatureStamp() {
                        showSignatureSheet = true
                    } else {
                        router.showPaywall = true
                    }
                }

                if orderedPages.count > 1 {
                    actionButton(title: L10n.tr("Move Left", locale: locale), symbol: "arrow.left.square") {
                        moveActivePage(offset: -1)
                    }
                    .disabled(selectedPageIndex <= 0)

                    actionButton(title: L10n.tr("Move Right", locale: locale), symbol: "arrow.right.square") {
                        moveActivePage(offset: 1)
                    }
                    .disabled(selectedPageIndex >= orderedPages.count - 1)
                }

                actionButton(title: L10n.tr("Delete", locale: locale), symbol: "trash", isDestructive: true) {
                    showDeletePageConfirm = true
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(ThemeColors.cardBackground)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private func actionButton(
        title: String,
        symbol: String,
        showProBadge: Bool = false,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: symbol)
                        .font(.title3.weight(.semibold))
                        .frame(width: 28, height: 24)
                        .accessibilityHidden(true)
                    if showProBadge {
                        Image(systemName: "lock.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemeColors.amberSeal)
                            .offset(x: 4, y: -3)
                            .accessibilityHidden(true)
                    }
                }
                Text(title)
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(isDestructive ? ThemeColors.crimsonAlert : ThemeColors.textPrimary)
            .frame(minWidth: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func openAddPageFlow() {
        showAddPageSheet = true
    }

    private func moveActivePage(offset: Int) {
        let pages = orderedPages
        let targetIndex = selectedPageIndex + offset
        guard selectedPageIndex >= 0, selectedPageIndex < pages.count,
              targetIndex >= 0, targetIndex < pages.count else {
            return
        }
        HapticEngine.impact(.light)
        let current = pages[selectedPageIndex]
        let neighbor = pages[targetIndex]
        let tmp = current.pageIndex
        current.pageIndex = neighbor.pageIndex
        neighbor.pageIndex = tmp
        document.reindexPages()
        selectedPageIndex = targetIndex
        try? modelContext.save()
    }

    private func deleteActivePage() {
        guard let page = activePage else { return }
        HapticEngine.warning()
        DocumentStorageService.shared.deleteFiles(
            for: page,
            protectedSignatureFileName: preferences.savedSignatureFileName
        )
        document.pages.removeAll { $0.id == page.id }
        modelContext.delete(page)
        document.reindexPages()
        try? modelContext.save()
        syncWidgets()
    }

    @MainActor
    private func appendScannedImages(_ images: [UIImage]) async {
        guard !images.isEmpty else { return }
        let startIdx = orderedPages.count
        var createdPages: [ScannedPage] = []

        for (offset, img) in images.enumerated() {
            let pageID = UUID()
            guard let saved = try? DocumentStorageService.shared.savePageImage(img, pageID: pageID) else {
                continue
            }
            let page = ScannedPage(
                id: pageID,
                pageIndex: startIdx + offset,
                imageFileName: saved.imageFileName,
                thumbnailFileName: saved.thumbnailFileName,
                filterPreset: document.defaultFilter,
                rotationDegrees: 0,
                document: document
            )
            modelContext.insert(page)
            document.pages.append(page)
            createdPages.append(page)
        }

        guard !createdPages.isEmpty else {
            statusBanner = L10n.tr("Could not encode scanned page image.", locale: locale)
            return
        }

        document.reindexPages()
        try? modelContext.save()
        selectedPageIndex = max(0, document.sortedPages.count - createdPages.count)
        statusBanner = L10n.tr("Added %d page(s).", locale: locale, arguments: [createdPages.count])

        if preferences.autoOCREnabled {
            for page in createdPages where storeManager.canRunOCROnPage(pageIndex: page.pageIndex) {
                if let result = try? await VisionOCRService.recognizeText(
                    imageFileName: page.imageFileName,
                    filterPreset: page.filterPreset,
                    rotationDegrees: page.rotationDegrees
                ) {
                    page.ocrText = result.fullText
                    page.ocrBlocks = result.blocks
                    page.ocrUpdatedAt = Date()
                }
            }
            document.updatedAt = Date()
            try? modelContext.save()
        }
        syncWidgets()
    }

    @MainActor
    private func runOCROnActivePage() async {
        guard let page = activePage else { return }
        guard storeManager.canRunOCROnPage(pageIndex: selectedPageIndex) else {
            router.pendingPaywallAfterSheetDismiss = true
            showOCRSheet = false
            return
        }

        isProcessingOCR = true
        defer { isProcessingOCR = false }

        do {
            let result = try await VisionOCRService.recognizeText(
                imageFileName: page.imageFileName,
                filterPreset: page.filterPreset,
                rotationDegrees: page.rotationDegrees
            )
            page.ocrText = result.fullText
            page.ocrBlocks = result.blocks
            page.ocrUpdatedAt = Date()
            document.updatedAt = Date()
            try? modelContext.save()
            HapticEngine.success()
            syncWidgets()
        } catch {
            statusBanner = error.localizedDescription
        }
    }

    private func handlePendingFallbackAction() {
        guard let action = pendingFallbackAction else { return }
        pendingFallbackAction = nil
        switch action {
        case .camera:
            if DocumentCameraScannerView.isCameraScannerSupported {
                showCameraScanner = true
            }
        case .photos:
            showPhotoPicker = true
        case .files:
            showFileImporter = true
        case .sample:
            if let sampleImg = renderQuickSampleAppendImage() {
                Task { await appendScannedImages([sampleImg]) }
            }
        }
    }

    private func handlePendingPaywallAfterDismiss() {
        if router.pendingPaywallAfterSheetDismiss {
            router.pendingPaywallAfterSheetDismiss = false
            router.showPaywall = true
        }
    }

    private func syncWidgets() {
        VaultSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
    }

    private func renderQuickSampleAppendImage() -> UIImage? {
        let size = CGSize(width: 1240, height: 1754)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let titleSize: CGFloat = 34
            let bodySize: CGFloat = 26
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: titleSize, weight: .bold),
                .foregroundColor: UIColor.black
            ]
            ("APPENDED SCAN PAGE" as NSString).draw(at: CGPoint(x: 90, y: 160), withAttributes: attrs)
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: bodySize),
                .foregroundColor: UIColor.darkGray
            ]
            ("Added offline inside VaultScan Document Editor." as NSString).draw(
                at: CGPoint(x: 90, y: 240),
                withAttributes: bodyAttrs
            )
        }
    }
}

private struct OCRTextSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(VaultStoreManager.self) private var storeManager

    public let page: ScannedPage
    public let pageNumber: Int
    @Binding var isProcessingOCR: Bool
    public let onRunOCR: @MainActor () async -> Void
    public let onSaveText: @MainActor (String) -> Void

    @State private var draftText: String = ""
    @State private var copiedBanner = false

    private var isPageBeyondFreeOCRLimit: Bool {
        !storeManager.canRunOCROnPage(pageIndex: pageNumber - 1)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Label(
                        L10n.tr("Page %d · On-Device Vision OCR", locale: locale, arguments: [pageNumber]),
                        systemImage: "text.viewfinder"
                    )
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)

                    Spacer()

                    if isPageBeyondFreeOCRLimit {
                        Text(L10n.tr("PRO", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                TextEditor(text: $draftText)
                    .font(.system(.body, design: .monospaced))
                    .padding(10)
                    .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                    )
                    .padding(.horizontal, 16)

                if copiedBanner {
                    Text(L10n.tr("Copied OCR text to clipboard.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.emeraldOffline)
                }

                HStack(spacing: 12) {
                    Button {
                        Task {
                            await onRunOCR()
                            draftText = page.ocrText
                        }
                    } label: {
                        HStack {
                            if isProcessingOCR {
                                ProgressView()
                            } else {
                                Image(systemName: isPageBeyondFreeOCRLimit ? "lock.fill" : "sparkles")
                                    .accessibilityHidden(true)
                            }
                            Text(isPageBeyondFreeOCRLimit
                                 ? L10n.tr("Unlock Page 4+ OCR", locale: locale)
                                 : (draftText.isEmpty ? L10n.tr("Run Vision OCR", locale: locale) : L10n.tr("Re-run OCR", locale: locale)))
                        }
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isProcessingOCR)

                    Button {
                        UIPasteboard.general.string = draftText
                        HapticEngine.success()
                        copiedBanner = true
                    } label: {
                        Label(L10n.tr("Copy", locale: locale), systemImage: "doc.on.doc")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)
                            .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                            )
                    }
                    .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .background(ThemeColors.appBackground.ignoresSafeArea())
            .navigationTitle(L10n.tr("OCR Text", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        onSaveText(draftText)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                draftText = page.ocrText
            }
        }
    }
}

private struct DocumentMetadataEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext

    @Bindable var document: ScannedDocument
    let folders: [ScanFolder]
    let onSaved: () -> Void

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var tagsText: String = ""
    @State private var selectedFolderID: UUID? = nil
    @FocusState private var focusedField: Field?

    private enum Field {
        case title
        case tags
        case notes
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Document Details", locale: locale)) {
                    TextField(L10n.tr("Document Title", locale: locale), text: $title)
                        .focused($focusedField, equals: .title)

                    Picker(L10n.tr("Folder", locale: locale), selection: $selectedFolderID) {
                        Text(L10n.tr("No Folder", locale: locale)).tag(UUID?.none)
                        ForEach(folders) { folder in
                            Text(folder.name).tag(Optional(folder.id))
                        }
                    }

                    TextField(L10n.tr("Tags (comma-separated)", locale: locale), text: $tagsText)
                        .focused($focusedField, equals: .tags)
                }

                Section(L10n.tr("Notes", locale: locale)) {
                    TextField(L10n.tr("Optional archival notes", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .notes)
                }
            }
            .navigationTitle(L10n.tr("Document Info", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        document.title = ScannedDocument.sanitizeTitle(title)
                        document.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        let parsedTags = tagsText
                            .split(separator: ",")
                            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                        document.tags = ScannedDocument.cleanTags(parsedTags)
                        document.folder = folders.first(where: { $0.id == selectedFolderID })
                        document.updatedAt = Date()
                        try? modelContext.save()
                        onSaved()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                }
            }
            .onAppear {
                title = document.title
                notes = document.notes
                tagsText = document.tags.joined(separator: ", ")
                selectedFolderID = document.folder?.id
            }
        }
    }
}
