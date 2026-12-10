import SwiftData
import SwiftUI

public struct ReviewBinSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    @State private var showConfirmDelete = false
    @State private var pendingDeletionLimit: Int? = nil
    @State private var isDeleting = false
    @State private var statusMessage: String? = nil

    public init() {}

    private var stagedItems: [PhotoAssetItem] {
        scanner.stagedItems
    }

    private var remainingFree: Int {
        storeManager.remainingFreeDeletionsToday
    }

    private var exceedsFreeQuota: Bool {
        !storeManager.isPro && stagedItems.count > remainingFree
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    safetyPromiseBanner
                        .padding(.horizontal, 16)
                        .padding(.top, 12)

                    if stagedItems.isEmpty {
                        emptyBinState
                    } else {
                        List {
                            ForEach(stagedItems) { item in
                                stagedRow(item)
                                    .listRowBackground(ThemeColors.cardBackground)
                            }
                        }
                        .listStyle(.insetGrouped)
                        .scrollContentBackground(.hidden)
                    }

                    if !stagedItems.isEmpty {
                        footerBar
                    }
                }
            }
            .navigationTitle(L10n.tr("Safe Review Bin", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !stagedItems.isEmpty {
                        Button(L10n.tr("Rescue All", locale: locale)) {
                            HapticEngine.success()
                            scanner.rescueAll()
                        }
                        .foregroundStyle(ThemeColors.keepEmerald)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
            .alert(L10n.tr("Confirm Deletion", locale: locale), isPresented: $showConfirmDelete) {
                Button(L10n.tr("Move to Recently Deleted", locale: locale), role: .destructive) {
                    Task {
                        await executeDeletion(limit: pendingDeletionLimit)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                let count = pendingDeletionLimit ?? stagedItems.count
                Text(
                    scanner.isDemoMode
                        ? L10n.tr("Remove %lld demo item(s) from the Demo Library?", locale: locale, arguments: [count])
                        : L10n.tr(
                            "Move %lld item(s) to Apple Photos' Recently Deleted album? You can recover them there for 30 days.",
                            locale: locale,
                            arguments: [count]
                        )
                )
            }
            .alert(AppConstants.appName, isPresented: Binding(
                get: { statusMessage != nil },
                set: { if !$0 { statusMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {
                    if scanner.stagedItems.isEmpty {
                        dismiss()
                    }
                }
            } message: {
                Text(statusMessage ?? "")
            }
        }
    }

    private var safetyPromiseBanner: some View {
        CardSurface(padding: 12, cornerRadius: 16, borderColor: ThemeColors.keepEmerald.opacity(0.45)) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "shield.checkmark.fill")
                    .font(.title3)
                    .foregroundStyle(ThemeColors.keepEmerald)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Rescue Is Always 100% Free", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.keepEmerald)
                    Text(L10n.tr("Pull any photo back out anytime with zero paywall. Deleted Photos stay in iOS Recently Deleted for 30 days.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
        }
    }

    private func stagedRow(_ item: PhotoAssetItem) -> some View {
        HStack(spacing: 12) {
            AssetThumbnailView(item: item, targetSize: CGSize(width: 120, height: 120))
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(AppTypography.cardTitle)
                    .lineLimit(1)
                Text("\(item.primaryCategory.localizedTitle(locale: locale)) · \(item.formattedSize)")
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            Spacer()

            Button {
                HapticEngine.impact(.light)
                scanner.rescue(assetID: item.id)
            } label: {
                Label(L10n.tr("Rescue", locale: locale), systemImage: "arrow.uturn.backward")
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.keepEmerald)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(ThemeColors.keepEmerald.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    private var footerBar: some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        L10n.tr(
                            "%lld item(s) · %@",
                            locale: locale,
                            arguments: [stagedItems.count, ByteFormatting.formatCompactMB(scanner.stagedBytes)]
                        )
                    )
                    .font(AppTypography.sectionHeader)
                    Text(
                        storeManager.isPro
                            ? L10n.tr("Pro Unlimited Deletions", locale: locale)
                            : L10n.tr(
                                "Free quota remaining today: %lld / %lld",
                                locale: locale,
                                arguments: [remainingFree, AppConstants.freeDailyDeleteLimit]
                            )
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(exceedsFreeQuota ? ThemeColors.warningAmber : ThemeColors.textSecondary)
                }
                Spacer()
            }

            if exceedsFreeQuota {
                if remainingFree > 0 {
                    Button {
                        pendingDeletionLimit = remainingFree
                        showConfirmDelete = true
                    } label: {
                        Text(L10n.tr("Clean First %lld Free Items Today", locale: locale, arguments: [remainingFree]))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(ThemeColors.stageCoral, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isDeleting)
                }

                Button {
                    router.pendingPaywallAfterReviewBinDismiss = true
                    dismiss()
                } label: {
                    Text(L10n.tr("Unlock Unlimited Cleanings (Pro)", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    pendingDeletionLimit = nil
                    showConfirmDelete = true
                } label: {
                    HStack(spacing: 8) {
                        if isDeleting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "trash.fill")
                                .accessibilityHidden(true)
                        }
                        Text(L10n.tr("Delete %lld Item(s) Now", locale: locale, arguments: [stagedItems.count]))
                    }
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(ThemeColors.stageCoral, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isDeleting)
            }
        }
        .padding(16)
        .background(ThemeColors.cardBackground)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private var emptyBinState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "checkmark.shield.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(ThemeColors.keepEmerald)
                .accessibilityHidden(true)
            Text(L10n.tr("Review Bin Is Empty", locale: locale))
                .font(AppTypography.screenTitle)
            Text(L10n.tr("Swipe left or mark duplicates in Smart Clean to stage photos safely before deleting.", locale: locale))
                .font(AppTypography.body)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Spacer()
        }
    }

    private func executeDeletion(limit: Int?) async {
        isDeleting = true
        defer { isDeleting = false }

        do {
            let summary = try await scanner.commitStagedDeletions(
                maxItems: limit,
                modelContext: modelContext,
                storeManager: storeManager,
                preferences: preferences
            )
            HapticEngine.success()
            statusMessage = L10n.tr(
                "Cleaned %lld item(s) and reclaimed %@.",
                locale: locale,
                arguments: [summary.deletedCount, ByteFormatting.formatCompactMB(summary.reclaimedBytes)]
            )
        } catch {
            HapticEngine.warning()
            statusMessage = error.localizedDescription
        }
    }
}
