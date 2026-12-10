import SwiftData
import SwiftUI

public struct FoldersTagsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\ScanFolder.sortOrder), SortDescriptor(\ScanFolder.createdAt)])
    private var folders: [ScanFolder]

    @Query(sort: [SortDescriptor(\ScannedDocument.updatedAt, order: .reverse)])
    private var documents: [ScannedDocument]

    @State private var showNewFolderSheet = false
    @State private var editingFolder: ScanFolder? = nil
    @State private var showMergeSheet = false
    @State private var selectedTag: String? = nil

    public init() {}

    private var tagCounts: [(tag: String, count: Int)] {
        var counts: [String: (label: String, count: Int)] = [:]
        for doc in documents {
            for tag in doc.tags {
                let key = tag.lowercased()
                if let existing = counts[key] {
                    counts[key] = (existing.label, existing.count + 1)
                } else {
                    counts[key] = (tag, 1)
                }
            }
        }
        return counts.values
            .map { (tag: $0.label, count: $0.count) }
            .sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.tag.localizedCaseInsensitiveCompare($1.tag) == .orderedAscending
            }
    }

    private var documentsForSelectedTag: [ScannedDocument] {
        guard let selectedTag else { return [] }
        let key = selectedTag.lowercased()
        return documents.filter { doc in
            doc.tags.contains { $0.lowercased() == key }
        }
    }

    public var body: some View {
        NavigationStack {
            List {
                // Merge Tool Card
                Section {
                    Button {
                        if storeManager.canMergePDFs() {
                            showMergeSheet = true
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(ThemeColors.brandPrimary.opacity(0.14))
                                    .frame(width: 44, height: 44)
                                Image(systemName: "doc.on.doc.fill")
                                    .font(.title3)
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                    .accessibilityHidden(true)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(L10n.tr("Merge Documents into One PDF", locale: locale))
                                        .font(AppTypography.sectionHeader)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    if !storeManager.canMergePDFs() {
                                        Text(L10n.tr("PRO", locale: locale))
                                            .font(AppTypography.badge)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(ThemeColors.brandPrimary.opacity(0.16), in: Capsule())
                                            .foregroundStyle(ThemeColors.brandPrimary)
                                    }
                                }
                                Text(L10n.tr("Combine 2 or more scanned documents in custom order with zero watermarks.", locale: locale))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.textSecondary)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .disabled(documents.count < 2)
                } header: {
                    Text(L10n.tr("PDF Tools", locale: locale))
                }

                // Folders Section
                Section {
                    if folders.isEmpty {
                        Text(L10n.tr("No folders yet. Create folders to organize invoices, IDs, and receipts.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        ForEach(folders) { folder in
                            HStack(spacing: 12) {
                                Image(systemName: folder.iconName)
                                    .font(.title3)
                                    .foregroundStyle(ThemeColors.fromHex(folder.colorHex))
                                    .frame(width: 34, height: 34)
                                    .background(ThemeColors.fromHex(folder.colorHex).opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .accessibilityHidden(true)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(folder.name)
                                        .font(AppTypography.cardTitle)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    Text(L10n.tr("%d document(s)", locale: locale, arguments: [folder.documents.count]))
                                        .font(AppTypography.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }

                                Spacer()

                                Button {
                                    editingFolder = folder
                                } label: {
                                    Image(systemName: "pencil.circle")
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.tr("Edit %@", locale: locale, arguments: [folder.name]))
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    deleteFolder(folder)
                                } label: {
                                    Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                }
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text(L10n.tr("Folders", locale: locale))
                        Spacer()
                        if !storeManager.isPro {
                            Text(L10n.tr("%d/%d Free", locale: locale, arguments: [folders.count, AppConstants.freeFolderLimit]))
                                .font(AppTypography.badge)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }

                // Tags Section
                Section(L10n.tr("Tags", locale: locale)) {
                    if tagCounts.isEmpty {
                        Text(L10n.tr("Add tags inside Document Info to group scans across folders.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(tagCounts, id: \.tag) { item in
                                    let isSelected = selectedTag?.lowercased() == item.tag.lowercased()
                                    Button {
                                        HapticEngine.impact(.light)
                                        selectedTag = isSelected ? nil : item.tag
                                    } label: {
                                        Text("#\(item.tag) (\(item.count))")
                                            .font(AppTypography.caption.weight(.semibold))
                                            .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(
                                                isSelected ? ThemeColors.brandPrimary : ThemeColors.secondarySurface,
                                                in: Capsule()
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                                }
                            }
                            .padding(.vertical, 4)
                        }

                        if !documentsForSelectedTag.isEmpty {
                            ForEach(documentsForSelectedTag) { doc in
                                Button {
                                    router.openDocument(doc.id, pageIndex: 0)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(doc.title)
                                                .font(AppTypography.cardTitle)
                                                .foregroundStyle(ThemeColors.textPrimary)
                                            Text(L10n.tr("%d page(s)", locale: locale, arguments: [doc.pages.count]))
                                                .font(AppTypography.caption)
                                                .foregroundStyle(ThemeColors.textSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.up.right.square")
                                            .foregroundStyle(ThemeColors.brandPrimary)
                                            .accessibilityHidden(true)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ThemeColors.appBackground.ignoresSafeArea())
            .navigationTitle(L10n.tr("Folders & Merge", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if storeManager.canCreateFolder(currentCount: folders.count) {
                            showNewFolderSheet = true
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        Label(L10n.tr("New Folder", locale: locale), systemImage: "folder.badge.plus")
                    }
                }
            }
            .sheet(isPresented: $showNewFolderSheet, onDismiss: handlePendingPaywall) {
                FolderEditorSheetView(folder: nil, nextSortOrder: folders.count)
            }
            .sheet(item: $editingFolder, onDismiss: handlePendingPaywall) { folder in
                FolderEditorSheetView(folder: folder, nextSortOrder: folder.sortOrder)
            }
            .sheet(isPresented: $showMergeSheet, onDismiss: handlePendingPaywall) {
                MergeDocumentsSheetView(documents: documents)
            }
        }
    }

    private func deleteFolder(_ folder: ScanFolder) {
        HapticEngine.warning()
        for doc in folder.documents {
            doc.folder = nil
        }
        modelContext.delete(folder)
        try? modelContext.save()
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    private func handlePendingPaywall() {
        if router.pendingPaywallAfterSheetDismiss {
            router.pendingPaywallAfterSheetDismiss = false
            router.showPaywall = true
        }
    }
}
