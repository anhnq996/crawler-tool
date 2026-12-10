import AVKit
import CryptoKit
import PDFKit
import SwiftData
import SwiftUI

public struct MediaDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(VaultAuthService.self) private var authService

    @Bindable public var item: VaultItem

    @Query(sort: [SortDescriptor(\VaultAlbum.sortOrder), SortDescriptor(\VaultAlbum.createdAt)])
    private var allAlbums: [VaultAlbum]

    @State private var decryptedImage: UIImage? = nil
    @State private var decryptedPDFData: Data? = nil
    @State private var showVideoPlayer = false
    @State private var isLoadingMedia = true
    @State private var loadError: String? = nil
    @State private var exportErrorMessage: String? = nil
    @State private var shareURL: URL? = nil
    @State private var showDeleteConfirm = false
    @State private var showMetadataEditor = false
    @State private var committedZoomScale: CGFloat = 1.0
    @GestureState private var activePinchScale: CGFloat = 1.0

    public init(item: VaultItem) {
        self.item = item
    }

    private var scopedAlbums: [VaultAlbum] {
        allAlbums.filter { $0.vaultScope == authService.activeScope }
    }

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                mediaCanvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                metadataFooter
            }
        }
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    HapticEngine.selection()
                    item.isFavorite.toggle()
                    item.updatedAt = Date()
                    try? modelContext.save()
                } label: {
                    Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(item.isFavorite ? ThemeColors.crimsonAlert : ThemeColors.textPrimary)
                }
                .accessibilityLabel(L10n.tr("Favorite", locale: locale))

                Menu {
                    Button {
                        showMetadataEditor = true
                    } label: {
                        Label(L10n.tr("Edit Details & Album", locale: locale), systemImage: "pencil")
                    }

                    Button {
                        exportSingleItem()
                    } label: {
                        Label(L10n.tr("Export Decrypted Copy", locale: locale), systemImage: "square.and.arrow.up")
                    }

                    Divider()

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label(L10n.tr("Delete Permanently", locale: locale), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task(id: item.id) {
            await loadMediaContent()
        }
        .sheet(isPresented: $showVideoPlayer) {
            if let key = authService.activeEncryptionKey {
                EncryptedVideoPlayerSheet(item: item, encryptionKey: key)
            }
        }
        .sheet(isPresented: $showMetadataEditor) {
            EditItemMetadataSheet(item: item, albums: scopedAlbums)
        }
        .sheet(isPresented: Binding(
            get: { shareURL != nil },
            set: {
                if !$0 {
                    if let stale = shareURL {
                        VaultCryptoService.shared.deleteTemporaryExportFile(at: stale)
                    }
                    shareURL = nil
                }
            }
        )) {
            if let shareURL {
                ShareSheet(items: [shareURL])
            }
        }
        .alert(L10n.tr("Delete Encrypted Item?", locale: locale), isPresented: $showDeleteConfirm) {
            Button(L10n.tr("Delete Permanently", locale: locale), role: .destructive) {
                VaultDeletionHelper.deleteItem(item, in: modelContext)
                HapticEngine.warning()
                dismiss()
            }
            Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
        } message: {
            Text(L10n.tr("This permanently deletes the encrypted blob and thumbnail from your sandbox.", locale: locale))
        }
        .alert(AppConstants.appName, isPresented: Binding(
            get: { exportErrorMessage != nil },
            set: { if !$0 { exportErrorMessage = nil } }
        )) {
            Button(L10n.tr("OK", locale: locale), role: .cancel) {}
        } message: {
            Text(exportErrorMessage ?? "")
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                showVideoPlayer = false
                VaultCryptoService.shared.deleteAllTemporaryPlaybackFiles()
            }
        }
    }

    @ViewBuilder
    private var mediaCanvas: some View {
        if isLoadingMedia {
            ProgressView(L10n.tr("Decrypting in Memory...", locale: locale))
        } else if let loadError {
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.amberWarning)
                Text(loadError)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        } else {
            switch item.mediaKind {
            case .photo:
                if let decryptedImage {
                    let effectiveZoom = min(4.0, max(1.0, committedZoomScale * activePinchScale))
                    ScrollView([.horizontal, .vertical]) {
                        Image(uiImage: decryptedImage)
                            .resizable()
                            .scaledToFit()
                            .scaleEffect(effectiveZoom)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .accessibilityLabel(item.title)
                            .onTapGesture(count: 2) {
                                let target: CGFloat = committedZoomScale > 1.0 ? 1.0 : 2.2
                                if reduceMotion {
                                    committedZoomScale = target
                                } else {
                                    withAnimation(.spring(duration: 0.25)) {
                                        committedZoomScale = target
                                    }
                                }
                            }
                    }
                    .gesture(
                        MagnificationGesture()
                            .updating($activePinchScale) { value, state, _ in
                                state = value
                            }
                            .onEnded { value in
                                committedZoomScale = min(4.0, max(1.0, committedZoomScale * value))
                            }
                    )
                }
            case .pdf:
                if let decryptedPDFData {
                    PDFKitRepresentableView(data: decryptedPDFData)
                }
            case .video:
                VStack(spacing: 18) {
                    EncryptedThumbnailView(
                        item: item,
                        encryptionKey: authService.activeEncryptionKey
                    )
                    .frame(maxWidth: 320, maxHeight: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        Button {
                            showVideoPlayer = true
                        } label: {
                            Image(systemName: "play.circle.fill")
                                .font(.largeTitle)
                                .imageScale(.large)
                                .foregroundStyle(.white)
                                .shadow(radius: 8)
                        }
                        .accessibilityLabel(L10n.tr("Play Encrypted Video", locale: locale))
                    )

                    Button {
                        showVideoPlayer = true
                    } label: {
                        Label(L10n.tr("Play Encrypted Video", locale: locale), systemImage: "play.fill")
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 14)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    Text(L10n.tr("Plays via a temporary protected file that is shredded immediately on dismiss or app switch.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                .padding(20)
            }
        }
    }

    private var metadataFooter: some View {
        CardSurface(padding: 12, cornerRadius: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.album?.name ?? L10n.tr("All Vault Items", locale: locale))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(
                        "\(item.mediaKind.localizedTitle(locale: locale)) · \(VaultFormatting.formattedByteCount(item.byteSize)) · AES-256-GCM"
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer()
                Text(item.createdAt, style: .date)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
    }

    @MainActor
    private func loadMediaContent() async {
        isLoadingMedia = true
        loadError = nil
        defer { isLoadingMedia = false }

        guard let key = authService.activeEncryptionKey else {
            loadError = VaultCryptoError.missingEncryptionKey.localizedDescription
            return
        }

        if item.mediaKind == .video {
            return
        }

        let fileName = item.encryptedBlobFileName
        let scope = item.vaultScope
        do {
            let data = try await Task.detached(priority: .userInitiated) {
                try VaultCryptoService.shared.loadDecryptedData(
                    fileName: fileName,
                    scope: scope,
                    key: key
                )
            }.value
            guard !Task.isCancelled else { return }
            if item.mediaKind == .photo {
                if let img = UIImage(data: data) {
                    decryptedImage = img
                } else {
                    loadError = L10n.tr("Unable to decode image data.", locale: locale)
                }
            } else if item.mediaKind == .pdf {
                decryptedPDFData = data
            }
        } catch {
            if !Task.isCancelled {
                loadError = error.localizedDescription
            }
        }
    }

    @MainActor
    private func exportSingleItem() {
        guard let key = authService.activeEncryptionKey else {
            exportErrorMessage = VaultCryptoError.missingEncryptionKey.localizedDescription
            return
        }
        do {
            shareURL = try VaultCryptoService.shared.createTemporaryExportFile(
                for: item,
                key: key,
                includeShortIDSuffix: false
            )
        } catch {
            exportErrorMessage = error.localizedDescription
        }
    }
}

private struct EncryptedVideoPlayerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    let item: VaultItem
    let encryptionKey: SymmetricKey

    @State private var player: AVPlayer? = nil
    @State private var tempURL: URL? = nil
    @State private var errorText: String? = nil
    @State private var isSheetActive = true

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if let player {
                    VideoPlayer(player: player)
                        .ignoresSafeArea()
                } else if let errorText {
                    Text(errorText)
                        .font(AppTypography.body)
                        .foregroundStyle(.white)
                        .padding(24)
                } else {
                    ProgressView(L10n.tr("Decrypting Video...", locale: locale))
                        .tint(.white)
                        .foregroundStyle(.white)
                }
            }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        cleanupPlayback()
                        dismiss()
                    }
                }
            }
            .task {
                await preparePlayback()
            }
            .onDisappear {
                cleanupPlayback()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase != .active {
                    cleanupPlayback()
                    dismiss()
                }
            }
        }
    }

    @MainActor
    private func preparePlayback() async {
        isSheetActive = true
        let fileName = item.encryptedBlobFileName
        let scope = item.vaultScope
        let ext = item.originalExtension
        let key = encryptionKey
        do {
            let url = try await Task.detached(priority: .userInitiated) {
                let decrypted = try VaultCryptoService.shared.loadDecryptedData(
                    fileName: fileName,
                    scope: scope,
                    key: key
                )
                return try VaultCryptoService.shared.createTemporaryPlaybackFile(
                    decryptedData: decrypted,
                    fileExtension: ext
                )
            }.value

            guard isSheetActive && !Task.isCancelled else {
                VaultCryptoService.shared.deleteTemporaryFile(at: url)
                return
            }

            tempURL = url
            let avPlayer = AVPlayer(url: url)
            player = avPlayer
            avPlayer.play()
        } catch {
            if isSheetActive {
                errorText = error.localizedDescription
            }
        }
    }

    @MainActor
    private func cleanupPlayback() {
        isSheetActive = false
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        if let tempURL {
            VaultCryptoService.shared.deleteTemporaryFile(at: tempURL)
            self.tempURL = nil
        }
        VaultCryptoService.shared.deleteAllTemporaryPlaybackFiles()
    }
}

private struct PDFKitRepresentableView: UIViewRepresentable {
    let data: Data

    final class Coordinator {
        var loadedData: Data?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = PDFDocument(data: data)
        context.coordinator.loadedData = data
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document == nil || context.coordinator.loadedData != data {
            uiView.document = PDFDocument(data: data)
            context.coordinator.loadedData = data
        }
    }
}

private struct EditItemMetadataSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext

    @Bindable var item: VaultItem
    let albums: [VaultAlbum]

    @State private var titleText: String = ""
    @State private var notesText: String = ""
    @State private var selectedAlbumID: UUID? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Details", locale: locale)) {
                    TextField(L10n.tr("Title", locale: locale), text: $titleText)
                    TextField(L10n.tr("Private Notes", locale: locale), text: $notesText, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section(L10n.tr("Album", locale: locale)) {
                    Picker(L10n.tr("Album", locale: locale), selection: $selectedAlbumID) {
                        Text(L10n.tr("Unfiled", locale: locale)).tag(UUID?.none)
                        ForEach(albums) { album in
                            Text(album.name).tag(UUID?.some(album.id))
                        }
                    }
                }
            }
            .navigationTitle(L10n.tr("Edit Item", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        item.title = VaultItem.sanitizeTitle(titleText)
                        item.notes = notesText
                        item.album = albums.first { $0.id == selectedAlbumID }
                        item.updatedAt = Date()
                        try? modelContext.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                titleText = item.title
                notesText = item.notes
                selectedAlbumID = item.album?.id
            }
        }
    }
}
