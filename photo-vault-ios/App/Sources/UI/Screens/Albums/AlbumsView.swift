import SwiftData
import SwiftUI

public struct AlbumsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    @Query(sort: [SortDescriptor(\VaultAlbum.sortOrder), SortDescriptor(\VaultAlbum.createdAt)])
    private var allAlbums: [VaultAlbum]

    @Query
    private var allItems: [VaultItem]

    @State private var showCreateAlbumSheet = false
    @State private var albumPendingDelete: VaultAlbum? = nil

    public init() {}

    private var scopedAlbums: [VaultAlbum] {
        allAlbums.filter { $0.vaultScope == authService.activeScope }
    }

    private var scopedItems: [VaultItem] {
        allItems.filter { $0.vaultScope == authService.activeScope }
    }

    private var nonDemoAlbumCount: Int {
        allAlbums.filter { $0.vaultScope == .primary && !$0.isDemo }.count
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                List {
                    Section(L10n.tr("Vault Overview", locale: locale)) {
                        overviewRow(
                            title: L10n.tr("All Encrypted Items", locale: locale),
                            count: scopedItems.count,
                            symbol: "lock.square.stack.fill",
                            color: ThemeColors.brandAccent
                        )
                        overviewRow(
                            title: L10n.tr("Photos", locale: locale),
                            count: scopedItems.filter { $0.mediaKind == .photo }.count,
                            symbol: "photo.fill",
                            color: ThemeColors.shieldEmerald
                        )
                        overviewRow(
                            title: L10n.tr("Videos", locale: locale),
                            count: scopedItems.filter { $0.mediaKind == .video }.count,
                            symbol: "video.fill",
                            color: ThemeColors.amberWarning
                        )
                        overviewRow(
                            title: L10n.tr("PDF Documents", locale: locale),
                            count: scopedItems.filter { $0.mediaKind == .pdf }.count,
                            symbol: "doc.text.fill",
                            color: ThemeColors.brandPrimary
                        )
                    }

                    Section(L10n.tr("Encrypted Albums", locale: locale)) {
                        if scopedAlbums.isEmpty {
                            Text(L10n.tr("Tap + to organize your private photos, IDs, and documents into separate albums.", locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        } else {
                            ForEach(scopedAlbums) { album in
                                NavigationLink {
                                    VaultHomeView(albumFilter: album)
                                } label: {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(ThemeColors.fromHex(album.colorHex).opacity(0.18))
                                                .frame(width: 40, height: 40)
                                            Image(systemName: album.iconName)
                                                .foregroundStyle(ThemeColors.fromHex(album.colorHex))
                                        }

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(album.name)
                                                .font(AppTypography.cardTitle)
                                                .foregroundStyle(ThemeColors.textPrimary)
                                            Text(
                                                L10n.tr(
                                                    "%lld encrypted item(s)",
                                                    locale: locale,
                                                    arguments: [album.items.filter { $0.vaultScope == authService.activeScope }.count]
                                                )
                                            )
                                            .font(AppTypography.caption)
                                            .foregroundStyle(ThemeColors.textSecondary)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        albumPendingDelete = album
                                    } label: {
                                        Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle(L10n.tr("Albums", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if authService.activeScope == .primary &&
                            !storeManager.canCreateAlbum(currentNonDemoAlbumCount: nonDemoAlbumCount) {
                            router.showPaywall = true
                        } else {
                            showCreateAlbumSheet = true
                        }
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    .accessibilityLabel(L10n.tr("New Album", locale: locale))
                }
            }
            .sheet(isPresented: $showCreateAlbumSheet) {
                CreateAlbumSheetView(
                    scope: authService.activeScope,
                    nextSortOrder: scopedAlbums.count
                )
            }
            .confirmationDialog(
                L10n.tr("Delete Album?", locale: locale),
                isPresented: Binding(
                    get: { albumPendingDelete != nil },
                    set: { if !$0 { albumPendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let album = albumPendingDelete {
                    Button(L10n.tr("Delete Album Only (Keep Items)", locale: locale)) {
                        VaultDeletionHelper.deleteAlbum(album, deleteContainedItems: false, in: modelContext)
                        albumPendingDelete = nil
                    }
                    Button(L10n.tr("Delete Album & All Items", locale: locale), role: .destructive) {
                        VaultDeletionHelper.deleteAlbum(album, deleteContainedItems: true, in: modelContext)
                        albumPendingDelete = nil
                        HapticEngine.warning()
                    }
                    Button(L10n.tr("Cancel", locale: locale), role: .cancel) {
                        albumPendingDelete = nil
                    }
                }
            }
        }
    }

    private func overviewRow(title: String, count: Int, symbol: String, color: Color) -> some View {
        HStack {
            Label(title, systemImage: symbol)
                .foregroundStyle(ThemeColors.textPrimary)
                .tint(color)
            Spacer()
            Text("\(count)")
                .font(AppTypography.monoDigit)
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }
}

private struct CreateAlbumSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext

    let scope: VaultScope
    let nextSortOrder: Int

    @State private var name = ""
    @State private var selectedIcon = "lock.rectangle.stack.fill"
    @State private var selectedColorHex = "#0284C7"

    private let iconOptions = [
        "lock.rectangle.stack.fill",
        "person.text.rectangle.fill",
        "creditcard.fill",
        "heart.text.square.fill",
        "doc.richtext.fill",
        "key.fill"
    ]

    private let colorOptions = [
        "#0284C7",
        "#10B981",
        "#F59E0B",
        "#8B5CF6",
        "#EF4444"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Album Name", locale: locale)) {
                    TextField(L10n.tr("e.g. Passports & Banking", locale: locale), text: $name)
                }

                Section(L10n.tr("Icon", locale: locale)) {
                    HStack(spacing: 14) {
                        ForEach(Array(iconOptions.enumerated()), id: \.element) { index, icon in
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .background(
                                        selectedIcon == icon
                                            ? ThemeColors.fromHex(selectedColorHex).opacity(0.22)
                                            : ThemeColors.elevatedSurface,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                                    .foregroundStyle(
                                        selectedIcon == icon
                                            ? ThemeColors.fromHex(selectedColorHex)
                                            : ThemeColors.textSecondary
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr("Album Icon %lld", locale: locale, arguments: [index + 1]))
                        }
                    }
                }

                Section(L10n.tr("Accent Color", locale: locale)) {
                    HStack(spacing: 14) {
                        ForEach(colorOptions, id: \.self) { hex in
                            Button {
                                selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(ThemeColors.fromHex(hex))
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(.white, lineWidth: selectedColorHex == hex ? 3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle(L10n.tr("New Album", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Create", locale: locale)) {
                        let album = VaultAlbum(
                            name: VaultAlbum.sanitizeName(name),
                            iconName: selectedIcon,
                            colorHex: selectedColorHex,
                            vaultScope: scope,
                            sortOrder: nextSortOrder,
                            isDemo: false
                        )
                        modelContext.insert(album)
                        try? modelContext.save()
                        HapticEngine.success()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
