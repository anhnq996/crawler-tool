import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct DocumentRoute: Hashable {
    let id: UUID
    let initialPageIndex: Int?
}

public struct DocumentLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\ScannedDocument.updatedAt, order: .reverse)])
    private var documents: [ScannedDocument]

    @Query(sort: [SortDescriptor(\ScanFolder.sortOrder), SortDescriptor(\ScanFolder.createdAt)])
    private var folders: [ScanFolder]

    @State private var navigationPath: [DocumentRoute] = []
    @State private var searchText: String = ""
    @State private var selectedFolderID: UUID? = nil

    @State private var showCameraScanner = false
    @State private var showScannerFallbackSheet = false
    @State private var pendingFallbackAction: ScannerSourceAction? = nil
    @State private var showPhotoPicker = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showFileImporter = false
    @State private var statusBanner: String? = nil

    public init() {}

    private var nonDemoDocumentCount: Int {
        documents.filter { !$0.isDemo }.count
    }

    private var filteredDocuments: [ScannedDocument] {
        let byFolder = documents.filter { doc in
            guard let selectedFolderID else { return true }
            return doc.folder?.id == selectedFolderID
        }

        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return byFolder.sorted(by: sortComparator)
        } else {
            let bySearch = byFolder.filter { OCRTextIndexer.documentMatchesQuery($0, query: searchText) }
            return bySearch.sorted(by: sortComparator)
        }
    }

    private func sortComparator(_ lhs: ScannedDocument, _ rhs: ScannedDocument) -> Bool {
        switch preferences.sortOrder {
        case .newestFirst:
            return lhs.updatedAt > rhs.updatedAt
        case .oldestFirst:
            return lhs.updatedAt < rhs.updatedAt
        case .titleAZ:
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        case .pageCountDesc:
            if lhs.pages.count != rhs.pages.count {
                return lhs.pages.count > rhs.pages.count
            }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack(path: $navigationPath) {
            ZStack(alignment: .bottomTrailing) {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topStatusStrip
                    folderFilterBar

                    if filteredDocuments.isEmpty {
                        emptyLibraryView
                    } else if preferences.libraryGridView {
                        gridLibraryView
                    } else {
                        listLibraryView
                    }
                }

                floatingScanButton
            }
            .navigationTitle(L10n.tr("VaultScan"))
            .searchable(text: $searchText, prompt: L10n.tr("Search titles, tags, or OCR text"))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            if DocumentCameraScannerView.isCameraScannerSupported {
                                launchCameraWithLimitCheck()
                            } else {
                                showScannerFallbackSheet = true
                            }
                        } label: {
                            Label(L10n.tr("Scan Document"), systemImage: "camera.viewfinder")
                        }

                        Button {
                            if checkFreeDocumentLimit() {
                                showPhotoPicker = true
                            }
                        } label: {
                            Label(L10n.tr("Import Photos"), systemImage: "photo.on.rectangle")
                        }

                        Button {
                            if checkFreeDocumentLimit() {
                                showFileImporter = true
                            }
                        } label: {
                            Label(L10n.tr("Import PDF / Image"), systemImage: "folder.badge.plus")
                        }

                        Divider()

                        Picker(L10n.tr("Sort Order"), selection: $bindablePrefs.sortOrder) {
                            ForEach(DocumentSortOrder.allCases) { order in
                                Text(order.localizedTitle).tag(order)
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }

                    Button {
                        HapticEngine.impact(.light)
                        preferences.libraryGridView.toggle()
                    } label: {
                        Image(systemName: preferences.libraryGridView ? "list.bullet" : "square.grid.2x2")
                    }
                }
            }
            .navigationDestination(for: DocumentRoute.self) { route in
                if let doc = documents.first(where: { $0.id == route.id }) {
                    DocumentDetailView(document: doc, initialPageIndex: route.initialPageIndex)
                } else {
                    Text(L10n.tr("Document no longer exists."))
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            .onAppear {
                consumePendingNavigationIfNeeded()
                consumePendingScanIfNeeded()
            }
            .onChange(of: router.pendingDocumentID) { _, _ in
                consumePendingNavigationIfNeeded()
            }
            .onChange(of: router.pendingScanTrigger) { _, _ in
                consumePendingScanIfNeeded()
            }
            .fullScreenCover(isPresented: $showCameraScanner) {
                DocumentCameraScannerView(
                    onScanCompleted: { images in
                        showCameraScanner = false
                        Task {
                            await createDocument(from: images)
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
            .sheet(isPresented: $showScannerFallbackSheet, onDismiss: handlePendingFallbackAction) {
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
                maxSelectionCount: 12,
                matching: .images
            )
            .onChange(of: selectedPhotoItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    let images = await DocumentImportHelper.imagesFromPhotoPickerItems(newItems)
                    selectedPhotoItems = []
                    await createDocument(from: images)
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.pdf, .image],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    Task {
                        let images = await Task.detached(priority: .userInitiated) {
                            DocumentImportHelper.imagesFromFileURLs(urls)
                        }.value
                        let baseName = urls.first?.deletingPathExtension().lastPathComponent
                        await createDocument(from: images, suggestedTitle: baseName)
                    }
                }
            }
            .alert(L10n.tr("VaultScan"), isPresented: Binding(
                get: { statusBanner != nil },
                set: { if !$0 { statusBanner = nil } }
            )) {
                Button(L10n.tr("OK"), role: .cancel) {}
            } message: {
                Text(statusBanner ?? "")
            }
        }
    }

    private var topStatusStrip: some View {
        HStack(spacing: 8) {
            OfflineBadgePill(text: L10n.tr("Offline Encrypted"))

            Spacer()

            if !storeManager.isPro {
                Button {
                    router.showPaywall = true
                } label: {
                    Text(L10n.tr("%d/%d Free Docs", nonDemoDocumentCount, AppConstants.freeDocumentLimit))
                        .font(AppTypography.badge)
                        .foregroundStyle(
                            nonDemoDocumentCount >= AppConstants.freeDocumentLimit
                            ? ThemeColors.amberSeal
                            : ThemeColors.brandPrimary
                        )
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(ThemeColors.brandPrimary.opacity(0.12), in: Capsule())
                }
            } else {
                Text(L10n.tr("%d document(s)", documents.count))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private var folderFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                folderFilterChip(id: nil, title: L10n.tr("All Docs"), colorHex: nil)
                ForEach(folders) { folder in
                    folderFilterChip(id: folder.id, title: folder.name, colorHex: folder.colorHex)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private func folderFilterChip(id: UUID?, title: String, colorHex: String?) -> some View {
        let isSelected = selectedFolderID == id
        return Button {
            HapticEngine.impact(.light)
            selectedFolderID = id
        } label: {
            HStack(spacing: 6) {
                if let colorHex {
                    Circle()
                        .fill(ThemeColors.fromHex(colorHex))
                        .frame(width: 8, height: 8)
                }
                Text(title)
                    .font(AppTypography.caption.weight(.semibold))
            }
            .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? ThemeColors.brandPrimary : ThemeColors.cardBackground, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var gridLibraryView: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 162, maximum: 220), spacing: 14)],
                spacing: 14
            ) {
                ForEach(filteredDocuments) { doc in
                    NavigationLink(value: DocumentRoute(id: doc.id, initialPageIndex: nil)) {
                        DocumentGridCard(document: doc)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        documentContextActions(for: doc)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 96)
        }
    }

    private var listLibraryView: some View {
        List {
            ForEach(filteredDocuments) { doc in
                NavigationLink(value: DocumentRoute(id: doc.id, initialPageIndex: nil)) {
                    DocumentListRow(document: doc)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        deleteDocument(doc)
                    } label: {
                        Label(L10n.tr("Delete"), systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        doc.isFavorite.toggle()
                        doc.updatedAt = Date()
                        try? modelContext.save()
                    } label: {
                        Label(L10n.tr("Favorite"), systemImage: doc.isFavorite ? "star.slash" : "star.fill")
                    }
                    .tint(ThemeColors.amberSeal)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: 82)
        }
    }

    private var emptyLibraryView: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(ThemeColors.brandPrimary.opacity(0.12))
                    .frame(width: 92, height: 92)
                Image(systemName: "doc.viewfinder.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 6) {
                Text(searchText.isEmpty ? L10n.tr("Your Offline Vault Is Ready") : L10n.tr("No Matching Documents"))
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(searchText.isEmpty
                     ? L10n.tr("Scan paper documents, import photos or PDFs, or load sample documents to test OCR and exports.")
                     : L10n.tr("Try another keyword or clear your active folder filter."))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }

            if searchText.isEmpty {
                Button {
                    DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                    syncWidgets()
                } label: {
                    Label(L10n.tr("Load Sample Documents"), systemImage: "doc.on.doc")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(ThemeColors.brandPrimary.opacity(0.12), in: Capsule())
                }
            }
            Spacer()
        }
    }

    private var floatingScanButton: some View {
        Button {
            HapticEngine.impact(.medium)
            triggerPrimaryScanAction()
        } label: {
            Label(L10n.tr("Scan"), systemImage: "doc.viewfinder.fill")
                .font(AppTypography.sectionHeader)
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 15)
                .background(ThemeColors.brandPrimary, in: Capsule())
                .shadow(color: ThemeColors.brandPrimary.opacity(0.32), radius: 12, y: 6)
        }
        .padding(.trailing, 20)
        .padding(.bottom, 18)
    }

    @ViewBuilder
    private func documentContextActions(for doc: ScannedDocument) -> some View {
        Button {
            doc.isFavorite.toggle()
            doc.updatedAt = Date()
            try? modelContext.save()
        } label: {
            Label(
                doc.isFavorite ? L10n.tr("Remove Favorite") : L10n.tr("Mark Favorite"),
                systemImage: doc.isFavorite ? "star.slash" : "star"
            )
        }

        Button(role: .destructive) {
            deleteDocument(doc)
        } label: {
            Label(L10n.tr("Delete Document"), systemImage: "trash")
        }
    }

    private func checkFreeDocumentLimit() -> Bool {
        guard storeManager.canAddDocument(currentNonDemoCount: nonDemoDocumentCount) else {
            router.showPaywall = true
            return false
        }
        return true
    }

    private func launchCameraWithLimitCheck() {
        guard checkFreeDocumentLimit() else { return }
        if DocumentCameraScannerView.isCameraScannerSupported {
            showCameraScanner = true
        } else {
            showScannerFallbackSheet = true
        }
    }

    private func triggerPrimaryScanAction() {
        guard checkFreeDocumentLimit() else { return }
        if DocumentCameraScannerView.isCameraScannerSupported {
            showCameraScanner = true
        } else {
            showScannerFallbackSheet = true
        }
    }

    private func consumePendingNavigationIfNeeded() {
        guard let targetID = router.pendingDocumentID else { return }
        router.pendingDocumentID = nil
        let targetPage = router.pendingPageIndex
        router.pendingPageIndex = nil

        if documents.contains(where: { $0.id == targetID }) {
            selectedFolderID = nil
            navigationPath = [DocumentRoute(id: targetID, initialPageIndex: targetPage)]
        }
    }

    private func consumePendingScanIfNeeded() {
        guard router.pendingScanTrigger else { return }
        router.pendingScanTrigger = false
        triggerPrimaryScanAction()
    }

    private func createQuickSampleAndOpen() {
        let doc = DemoDataSeeder.createQuickSampleDocument(
            into: modelContext,
            filter: preferences.defaultFilter
        )
        syncWidgets()
        navigationPath = [DocumentRoute(id: doc.id, initialPageIndex: 0)]
    }

    @MainActor
    private func createDocument(from images: [UIImage], suggestedTitle: String? = nil) async {
        guard !images.isEmpty else { return }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, HH:mm"
        let defaultTitle = L10n.tr("Scan — %@", formatter.string(from: Date()))
        let cleanTitle = suggestedTitle.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 } ?? defaultTitle

        let targetFolder = selectedFolderID.flatMap { id in folders.first(where: { $0.id == id }) }
        let doc = ScannedDocument(
            title: cleanTitle,
            defaultFilter: preferences.defaultFilter,
            isDemo: false,
            folder: targetFolder
        )
        modelContext.insert(doc)

        var createdPages: [ScannedPage] = []
        for (idx, image) in images.enumerated() {
            let pageID = UUID()
            guard let saved = try? DocumentStorageService.shared.savePageImage(image, pageID: pageID) else {
                continue
            }
            let page = ScannedPage(
                id: pageID,
                pageIndex: idx,
                imageFileName: saved.imageFileName,
                thumbnailFileName: saved.thumbnailFileName,
                filterPreset: preferences.defaultFilter,
                rotationDegrees: 0,
                document: doc
            )
            modelContext.insert(page)
            doc.pages.append(page)
            createdPages.append(page)
        }

        try? modelContext.save()
        syncWidgets()
        HapticEngine.success()

        navigationPath = [DocumentRoute(id: doc.id, initialPageIndex: 0)]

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
            doc.updatedAt = Date()
            try? modelContext.save()
            syncWidgets()
        }
    }

    private func handlePendingFallbackAction() {
        guard let action = pendingFallbackAction else { return }
        pendingFallbackAction = nil
        switch action {
        case .camera:
            launchCameraWithLimitCheck()
        case .photos:
            if checkFreeDocumentLimit() {
                showPhotoPicker = true
            }
        case .files:
            if checkFreeDocumentLimit() {
                showFileImporter = true
            }
        case .sample:
            if checkFreeDocumentLimit() {
                createQuickSampleAndOpen()
            }
        }
    }

    private func deleteDocument(_ doc: ScannedDocument) {
        HapticEngine.warning()
        DocumentStorageService.shared.deleteFiles(
            for: doc,
            protectedSignatureFileName: preferences.savedSignatureFileName
        )
        modelContext.delete(doc)
        try? modelContext.save()
        syncWidgets()
    }

    private func syncWidgets() {
        VaultSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
    }
}

private struct DocumentGridCard: View {
    let document: ScannedDocument

    private var firstPage: ScannedPage? {
        document.sortedPages.first
    }

    var body: some View {
        CardSurface(padding: 10, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    PageThumbnailView(
                        fileName: document.coverThumbnailFileName,
                        filterPreset: firstPage?.filterPreset ?? document.defaultFilter,
                        rotationDegrees: firstPage?.rotationDegrees ?? 0
                    )
                    .frame(height: 166)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    HStack(spacing: 4) {
                        if document.hasOCRText {
                            Image(systemName: "text.viewfinder")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(ThemeColors.amberSeal, in: Circle())
                        }
                        if document.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(ThemeColors.brandPrimary, in: Circle())
                        }
                    }
                    .padding(6)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(document.title)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(2)

                    HStack {
                        Text(L10n.tr("%d page(s)", document.pages.count))
                            .font(AppTypography.monoMetadata)
                            .foregroundStyle(ThemeColors.textSecondary)

                        Spacer()

                        if let folder = document.folder {
                            Circle()
                                .fill(ThemeColors.fromHex(folder.colorHex))
                                .frame(width: 8, height: 8)
                        }
                    }
                }
            }
        }
    }
}

private struct DocumentListRow: View {
    let document: ScannedDocument

    private var firstPage: ScannedPage? {
        document.sortedPages.first
    }

    var body: some View {
        HStack(spacing: 12) {
            PageThumbnailView(
                fileName: document.coverThumbnailFileName,
                filterPreset: firstPage?.filterPreset ?? document.defaultFilter,
                rotationDegrees: firstPage?.rotationDegrees ?? 0
            )
            .frame(width: 52, height: 70)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(document.title)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(1)
                    if document.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.amberSeal)
                    }
                }

                Text(document.updatedAt, style: .date)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)

                HStack(spacing: 8) {
                    Text(L10n.tr("%d page(s)", document.pages.count))
                        .font(AppTypography.monoMetadata)
                        .foregroundStyle(ThemeColors.textSecondary)

                    if document.hasOCRText {
                        Text(L10n.tr("OCR"))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.amberSeal)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(ThemeColors.amberSeal.opacity(0.14), in: Capsule())
                    }

                    if let folder = document.folder {
                        Text(folder.name)
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.fromHex(folder.colorHex))
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}
