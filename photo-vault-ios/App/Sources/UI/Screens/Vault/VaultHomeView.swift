import CryptoKit
import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct VaultHomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    public let albumFilter: VaultAlbum?

    @Query(sort: [SortDescriptor(\VaultItem.createdAt, order: .reverse)])
    private var allItems: [VaultItem]

    @Query(sort: [SortDescriptor(\VaultAlbum.sortOrder), SortDescriptor(\VaultAlbum.createdAt)])
    private var allAlbums: [VaultAlbum]

    @State private var searchText = ""
    @State private var selectedFilter: VaultMediaFilter = .all
    @State private var isGridLayout = true
    @State private var isSelecting = false
    @State private var selectedItemIDs = Set<UUID>()
    @State private var showPhotosPicker = false
    @State private var selectedPickerItems: [PhotosPickerItem] = []
    @State private var showFileImporter = false
    @State private var isImporting = false
    @State private var pendingDeleteOriginalIDs: [String] = []
    @State private var showDeleteOriginalsConfirm = false
    @State private var showMoveAlbumSheet = false
    @State private var showBatchDeleteConfirm = false
    @State private var batchShareURLs: [URL] = []
    @State private var statusMessage: String? = nil

    private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    public init(albumFilter: VaultAlbum? = nil) {
        self.albumFilter = albumFilter
    }

    private var scopedAlbums: [VaultAlbum] {
        allAlbums.filter { $0.vaultScope == authService.activeScope }
    }

    private var scopedItems: [VaultItem] {
        allItems.filter { item in
            guard item.vaultScope == authService.activeScope else { return false }
            if let albumFilter {
                return item.album?.id == albumFilter.id
            }
            return true
        }
    }

    private var primaryNonDemoCount: Int {
        allItems.filter { $0.vaultScope == .primary && !$0.isDemo }.count
    }

    private var filteredItems: [VaultItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let filtered = scopedItems.filter { item in
            switch selectedFilter {
            case .all:
                break
            case .photos:
                guard item.mediaKind == .photo else { return false }
            case .videos:
                guard item.mediaKind == .video else { return false }
            case .pdfs:
                guard item.mediaKind == .pdf else { return false }
            case .favorites:
                guard item.isFavorite else { return false }
            }

            if !query.isEmpty {
                let haystack = "\(item.title) \(item.notes) \(item.album?.name ?? "")".lowercased()
                return haystack.contains(query)
            }
            return true
        }

        switch preferences.preferredSortOrder {
        case .newestFirst:
            return filtered.sorted { $0.createdAt > $1.createdAt }
        case .oldestFirst:
            return filtered.sorted { $0.createdAt < $1.createdAt }
        case .titleAscending:
            return filtered.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .largestFirst:
            return filtered.sorted { $0.byteSize > $1.byteSize }
        }
    }

    private var selectedItems: [VaultItem] {
        scopedItems.filter { selectedItemIDs.contains($0.id) }
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        let content = ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBanner
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                filterStrip
                    .padding(.vertical, 10)

                if filteredItems.isEmpty {
                    emptyStateView
                } else if isGridLayout {
                    gridView
                } else {
                    listView
                }

                if isSelecting && !selectedItemIDs.isEmpty {
                    multiSelectActionBar
                }
            }

            if isImporting {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                CardSurface(padding: 20, cornerRadius: 18) {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text(L10n.tr("Encrypting Media (AES-256-GCM)...", locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }
            }
        }
        .navigationTitle(albumFilter?.name ?? L10n.tr("Encrypted Vault", locale: locale))
        .navigationBarTitleDisplayMode(albumFilter == nil ? .large : .inline)
        .searchable(text: $searchText, prompt: L10n.tr("Search encrypted items", locale: locale))
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !scopedItems.isEmpty {
                    Button(isSelecting ? L10n.tr("Done", locale: locale) : L10n.tr("Select", locale: locale)) {
                        HapticEngine.selection()
                        isSelecting.toggle()
                        if !isSelecting {
                            selectedItemIDs.removeAll()
                        }
                    }
                }

                Menu {
                    Button {
                        showPhotosPicker = true
                    } label: {
                        Label(L10n.tr("Import Photos & Videos", locale: locale), systemImage: "photo.on.rectangle.angled")
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label(L10n.tr("Import PDF or File", locale: locale), systemImage: "doc.badge.plus")
                    }

                    Divider()

                    Picker(L10n.tr("Sort Order", locale: locale), selection: $bindablePrefs.preferredSortOrder) {
                        ForEach(VaultSortOrder.allCases) { order in
                            Text(order.localizedTitle(locale: locale)).tag(order)
                        }
                    }

                    Button {
                        isGridLayout.toggle()
                    } label: {
                        Label(
                            isGridLayout ? L10n.tr("Switch to List View", locale: locale) : L10n.tr("Switch to Grid View", locale: locale),
                            systemImage: isGridLayout ? "list.bullet" : "square.grid.3x3.fill"
                        )
                    }

                    Divider()

                    Button {
                        HapticEngine.impact(.medium)
                        authService.lockVault()
                    } label: {
                        Label(L10n.tr("Lock Vault Now", locale: locale), systemImage: "lock.fill")
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
                .accessibilityLabel(L10n.tr("Vault Actions", locale: locale))
            }
        }
        .photosPicker(
            isPresented: $showPhotosPicker,
            selection: $selectedPickerItems,
            maxSelectionCount: nil,
            selectionBehavior: .ordered,
            matching: .any(of: [.images, .videos])
        )
        .onChange(of: selectedPickerItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            let snapshot = newItems
            selectedPickerItems = []
            Task { @MainActor in
                await handlePhotosImport(snapshot)
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.pdf, .image, .movie],
            allowsMultipleSelection: true
        ) { result in
            Task { @MainActor in
                await handleFileImport(result)
            }
        }
        .sheet(isPresented: $showMoveAlbumSheet) {
            MoveToAlbumSheetView(
                albums: scopedAlbums,
                onSelect: { destination in
                    for item in selectedItems {
                        item.album = destination
                        item.updatedAt = Date()
                    }
                    try? modelContext.save()
                    selectedItemIDs.removeAll()
                    isSelecting = false
                    showMoveAlbumSheet = false
                    HapticEngine.success()
                }
            )
        }
        .sheet(isPresented: Binding(
            get: { !batchShareURLs.isEmpty },
            set: {
                if !$0 {
                    for url in batchShareURLs {
                        VaultCryptoService.shared.deleteTemporaryExportFile(at: url)
                    }
                    batchShareURLs = []
                }
            }
        )) {
            if !batchShareURLs.isEmpty {
                ShareSheet(items: batchShareURLs)
            }
        }
        .confirmationDialog(
            L10n.tr("Remove Imported Originals from Apple Photos?", locale: locale),
            isPresented: $showDeleteOriginalsConfirm,
            titleVisibility: .visible
        ) {
            Button(
                L10n.tr("Delete %lld Original(s) from Photos", locale: locale, arguments: [pendingDeleteOriginalIDs.count]),
                role: .destructive
            ) {
                let ids = pendingDeleteOriginalIDs
                pendingDeleteOriginalIDs = []
                Task { @MainActor in
                    let deleted = await MediaImportService.deleteAssetsFromPhotoLibrary(identifiers: ids)
                    statusMessage = deleted
                        ? L10n.tr("Originals removed from Apple Photos. Encrypted copies remain safe inside AegisVault.", locale: locale)
                        : L10n.tr("Could not delete originals from Apple Photos (permission denied or canceled).", locale: locale)
                }
            }
            Button(L10n.tr("Keep Originals", locale: locale), role: .cancel) {
                pendingDeleteOriginalIDs = []
            }
        } message: {
            Text(L10n.tr("Encrypted copies are now stored safely in AegisVault. You can optionally remove the originals from your device Photo Library.", locale: locale))
        }
        .alert(L10n.tr("Delete Selected Items?", locale: locale), isPresented: $showBatchDeleteConfirm) {
            Button(L10n.tr("Delete Permanently", locale: locale), role: .destructive) {
                VaultDeletionHelper.deleteItems(selectedItems, in: modelContext)
                selectedItemIDs.removeAll()
                isSelecting = false
                HapticEngine.warning()
            }
            Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
        } message: {
            Text(L10n.tr("This permanently removes the selected items and their encrypted media blobs and thumbnails from this device.", locale: locale))
        }
        .alert(AppConstants.appName, isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button(L10n.tr("OK", locale: locale), role: .cancel) {}
        } message: {
            Text(statusMessage ?? "")
        }

        if albumFilter == nil {
            NavigationStack {
                content
            }
        } else {
            content
        }
    }

    private var headerBanner: some View {
        CardSurface(padding: 12, cornerRadius: 16) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.title3)
                    .foregroundStyle(ThemeColors.shieldEmerald)

                VStack(alignment: .leading, spacing: 2) {
                    if authService.activeScope == .primary && !storeManager.isPro {
                        Text(
                            L10n.tr(
                                "0 Ads · Free Tier · %lld/%lld encrypted items",
                                locale: locale,
                                arguments: [primaryNonDemoCount, AppConstants.freeItemLimit]
                            )
                        )
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textPrimary)
                    } else {
                        Text(L10n.tr("0 Ads · AES-256-GCM Encrypted Sandbox", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Text(
                        L10n.tr(
                            "%lld item(s) · Privacy Curtain Active",
                            locale: locale,
                            arguments: [scopedItems.count]
                        )
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }

                Spacer()

                if authService.activeScope == .primary && !storeManager.isPro {
                    Button(L10n.tr("Pro", locale: locale)) {
                        router.showPaywall = true
                    }
                    .font(AppTypography.badge)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(ThemeColors.brandPrimary, in: Capsule())
                    .foregroundStyle(.white)
                }
            }
        }
    }

    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VaultMediaFilter.allCases) { filter in
                    let isActive = selectedFilter == filter
                    Button {
                        HapticEngine.selection()
                        selectedFilter = filter
                    } label: {
                        Text(filter.localizedTitle(locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(isActive ? .white : ThemeColors.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                isActive ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isActive ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var gridView: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(filteredItems) { item in
                    let isSelected = selectedItemIDs.contains(item.id)
                    if isSelecting {
                        Button {
                            toggleSelection(for: item)
                        } label: {
                            gridTile(item: item, isSelected: isSelected)
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink {
                            MediaDetailView(item: item)
                        } label: {
                            gridTile(item: item, isSelected: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
        }
    }

    private func gridTile(item: VaultItem, isSelected: Bool) -> some View {
        ZStack(alignment: .topTrailing) {
            EncryptedThumbnailView(
                item: item,
                encryptionKey: authService.activeEncryptionKey
            )
            .frame(height: 118)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected ? ThemeColors.brandAccent : ThemeColors.subtleBorder,
                        lineWidth: isSelected ? 2.5 : 1
                    )
            )

            VStack {
                HStack {
                    if item.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(Color.black.opacity(0.55), in: Circle())
                    }
                    Spacer()
                    if isSelecting {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? ThemeColors.brandAccent : .white)
                            .shadow(radius: 2)
                    }
                }
                Spacer()
                HStack {
                    if item.mediaKind == .video {
                        Label(VaultFormatting.formattedDuration(item.durationSeconds), systemImage: "video.fill")
                            .font(AppTypography.badge)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.65), in: Capsule())
                    } else if item.mediaKind == .pdf {
                        Label(L10n.tr("PDF", locale: locale), systemImage: "doc.text.fill")
                            .font(AppTypography.badge)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(ThemeColors.brandPrimary.opacity(0.85), in: Capsule())
                    }
                    Spacer()
                }
            }
            .padding(6)
        }
    }

    private var listView: some View {
        List {
            ForEach(filteredItems) { item in
                let isSelected = selectedItemIDs.contains(item.id)
                if isSelecting {
                    Button {
                        toggleSelection(for: item)
                    } label: {
                        listRow(item: item, isSelected: isSelected)
                    }
                } else {
                    NavigationLink {
                        MediaDetailView(item: item)
                    } label: {
                        listRow(item: item, isSelected: false)
                    }
                }
            }
            .onDelete { offsets in
                let targets = offsets.compactMap { $0 < filteredItems.count ? filteredItems[$0] : nil }
                VaultDeletionHelper.deleteItems(targets, in: modelContext)
            }
        }
        .listStyle(.plain)
    }

    private func listRow(item: VaultItem, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            if isSelecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? ThemeColors.brandAccent : ThemeColors.textSecondary)
            }

            EncryptedThumbnailView(
                item: item,
                encryptionKey: authService.activeEncryptionKey
            )
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(item.mediaKind.localizedTitle(locale: locale))
                    Text("·")
                    Text(VaultFormatting.formattedByteCount(item.byteSize))
                    if let album = item.album {
                        Text("·")
                        Text(album.name)
                            .lineLimit(1)
                    }
                }
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            }

            Spacer()

            if item.isFavorite {
                Image(systemName: "heart.fill")
                    .foregroundStyle(ThemeColors.crimsonAlert)
                    .font(.caption)
            }
        }
        .padding(.vertical, 2)
    }

    private var multiSelectActionBar: some View {
        HStack(spacing: 12) {
            Button {
                showMoveAlbumSheet = true
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "folder")
                    Text(L10n.tr("Move", locale: locale))
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity)
            }

            Button {
                for item in selectedItems {
                    item.isFavorite.toggle()
                    item.updatedAt = Date()
                }
                try? modelContext.save()
                selectedItemIDs.removeAll()
                isSelecting = false
                HapticEngine.selection()
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "heart")
                    Text(L10n.tr("Favorite", locale: locale))
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity)
            }

            Button {
                exportSelectedItems()
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up")
                    Text(L10n.tr("Export", locale: locale))
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity)
            }

            Button(role: .destructive) {
                showBatchDeleteConfirm = true
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "trash")
                    Text(L10n.tr("Delete", locale: locale))
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(ThemeColors.cardBackground)
        .overlay(Divider(), alignment: .top)
    }

    private var emptyStateView: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.14))
                    .frame(width: 90, height: 90)
                Image(systemName: "photo.badge.plus")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandAccent)
                    .accessibilityHidden(true)
            }

            Text(L10n.tr("Your Encrypted Vault Is Empty", locale: locale))
                .font(AppTypography.sectionHeader)
                .foregroundStyle(ThemeColors.textPrimary)

            Text(L10n.tr("Import photos, videos, or sensitive PDFs to seal them on-device with AES-256-GCM encryption.", locale: locale))
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            HStack(spacing: 12) {
                Button {
                    showPhotosPicker = true
                } label: {
                    Label(L10n.tr("Import Media", locale: locale), systemImage: "photo.on.rectangle")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button {
                    showFileImporter = true
                } label: {
                    Label(L10n.tr("Import PDF", locale: locale), systemImage: "doc.fill")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                        )
                }
            }
            Spacer()
        }
        .padding(20)
    }

    private func toggleSelection(for item: VaultItem) {
        HapticEngine.selection()
        if selectedItemIDs.contains(item.id) {
            selectedItemIDs.remove(item.id)
        } else {
            selectedItemIDs.insert(item.id)
        }
    }

    @MainActor
    private func handlePhotosImport(_ pickerItems: [PhotosPickerItem]) async {
        guard let key = authService.activeEncryptionKey else { return }
        isImporting = true
        defer { isImporting = false }

        let summary = await MediaImportService.importPhotosPickerItems(
            pickerItems,
            album: albumFilter,
            scope: authService.activeScope,
            key: key,
            isPro: storeManager.isPro,
            existingPrimaryNonDemoCount: primaryNonDemoCount,
            modelContext: modelContext,
            locale: locale
        )

        if summary.importedCount > 0 {
            HapticEngine.success()
            if !summary.importedAssetIdentifiers.isEmpty {
                pendingDeleteOriginalIDs = summary.importedAssetIdentifiers
                showDeleteOriginalsConfirm = true
            }
        }

        if summary.skippedForProVideo > 0 || summary.skippedForFreeLimit > 0 {
            if summary.skippedForProVideo > 0 && summary.importedCount == 0 {
                router.showPaywall = true
            } else if summary.skippedForFreeLimit > 0 {
                statusMessage = L10n.tr(
                    "Imported %lld item(s). Free tier supports up to %lld encrypted items; upgrade to Pro for unlimited vault storage.",
                    locale: locale,
                    arguments: [summary.importedCount, AppConstants.freeItemLimit]
                )
            } else if summary.skippedForProVideo > 0 {
                statusMessage = L10n.tr(
                    "Imported %lld photo(s). Video Vault requires AegisVault Pro.",
                    locale: locale,
                    arguments: [summary.importedCount]
                )
            }
        }
    }

    @MainActor
    private func handleFileImport(_ result: Result<[URL], Error>) async {
        guard let key = authService.activeEncryptionKey else { return }
        switch result {
        case .success(let urls):
            guard !urls.isEmpty else { return }
            isImporting = true
            defer { isImporting = false }

            let summary = await MediaImportService.importDocumentOrMediaURLs(
                urls,
                album: albumFilter,
                scope: authService.activeScope,
                key: key,
                isPro: storeManager.isPro,
                existingPrimaryNonDemoCount: primaryNonDemoCount,
                modelContext: modelContext,
                locale: locale
            )

            if summary.importedCount > 0 {
                HapticEngine.success()
            }
            if summary.skippedForProVideo > 0 && summary.importedCount == 0 {
                router.showPaywall = true
            } else if summary.skippedForFreeLimit > 0 {
                if summary.importedCount > 0 {
                    statusMessage = L10n.tr(
                        "Imported %lld item(s). Free tier supports up to %lld encrypted items; upgrade to Pro for unlimited vault storage.",
                        locale: locale,
                        arguments: [summary.importedCount, AppConstants.freeItemLimit]
                    )
                } else {
                    router.showPaywall = true
                }
            }
        case .failure(let error):
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func exportSelectedItems() {
        guard let key = authService.activeEncryptionKey else { return }
        var urls: [URL] = []
        for item in selectedItems {
            if let tempURL = try? VaultCryptoService.shared.createTemporaryExportFile(
                for: item,
                key: key,
                includeShortIDSuffix: true
            ) {
                urls.append(tempURL)
            }
        }
        if !urls.isEmpty {
            batchShareURLs = urls
            selectedItemIDs.removeAll()
            isSelecting = false
        } else {
            statusMessage = L10n.tr("Could not decrypt selected items for export.", locale: locale)
        }
    }
}

public struct EncryptedThumbnailView: View {
    public let item: VaultItem
    public let encryptionKey: SymmetricKey?

    @State private var thumbnailImage: UIImage? = nil

    public init(item: VaultItem, encryptionKey: SymmetricKey?) {
        self.item = item
        self.encryptionKey = encryptionKey
    }

    public var body: some View {
        ZStack {
            ThemeColors.elevatedSurface
            if let thumbnailImage {
                Image(uiImage: thumbnailImage)
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            } else {
                Image(systemName: item.mediaKind.sfSymbol)
                    .font(.title2)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .task(id: "\(item.id.uuidString)-\(item.vaultScopeRaw)-\(encryptionKey != nil)") {
            guard let key = encryptionKey else {
                thumbnailImage = nil
                return
            }
            let fileName = item.encryptedThumbnailFileName
            let scope = item.vaultScope
            let loaded = await Task.detached(priority: .userInitiated) {
                VaultCryptoService.shared.loadDecryptedImage(
                    fileName: fileName,
                    scope: scope,
                    key: key
                )
            }.value
            guard !Task.isCancelled else { return }
            thumbnailImage = loaded
        }
    }
}

private struct MoveToAlbumSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let albums: [VaultAlbum]
    let onSelect: (VaultAlbum?) -> Void

    var body: some View {
        NavigationStack {
            List {
                Button {
                    onSelect(nil)
                } label: {
                    Label(L10n.tr("Unfiled (All Vault Items)", locale: locale), systemImage: "tray")
                }

                ForEach(albums) { album in
                    Button {
                        onSelect(album)
                    } label: {
                        Label(album.name, systemImage: album.iconName)
                            .foregroundStyle(ThemeColors.fromHex(album.colorHex))
                    }
                }
            }
            .navigationTitle(L10n.tr("Move to Album", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}
