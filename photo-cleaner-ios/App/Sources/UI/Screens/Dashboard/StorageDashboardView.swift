import SwiftData
import SwiftUI
import UIKit

public struct StorageDashboardView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    @Query(sort: [SortDescriptor(\CleaningHistoryEntry.cleanedAt, order: .reverse)])
    private var historyEntries: [CleaningHistoryEntry]

    public init() {}

    private var lifetimeReclaimedBytes: Int64 {
        historyEntries.reduce(Int64(0)) { $0 + max(0, $1.bytesReclaimed) }
    }

    private var lifetimeCleanedCount: Int {
        historyEntries.reduce(0) { $0 + max(0, $1.itemsDeleted) }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if scanner.isDemoMode {
                            demoModeBanner
                        } else if !scanner.permissionState.isReadable {
                            permissionBanner
                        }

                        storageRingCard
                        scanActionCard
                        categoryBreakdownSection
                        lifetimeAndQuotaRow
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, scanner.stagedCount > 0 ? 84 : 24)
                }
            }
            .navigationTitle(AppConstants.appName)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !storeManager.isPro {
                        Button {
                            router.showPaywall = true
                        } label: {
                            Label(L10n.tr("Pro", locale: locale), systemImage: "sparkles")
                                .font(AppTypography.badge)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                        }
                    }
                }
            }
        }
    }

    private var demoModeBanner: some View {
        CardSurface(padding: 12, cornerRadius: 16, borderColor: ThemeColors.brandPrimary.opacity(0.35)) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles.tv.fill")
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Demo Library Active", locale: locale))
                        .font(AppTypography.cardTitle)
                    Text(L10n.tr("Exploring synthetic photos & videos safely offline.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer()
                Button(L10n.tr("Use Photos", locale: locale)) {
                    Task {
                        let status = await scanner.requestPhotosPermission()
                        if status.isReadable {
                            preferences.useDemoLibrary = false
                            scanner.startScan(
                                preferences: preferences,
                                storeManager: storeManager,
                                modelContext: modelContext
                            )
                        }
                    }
                }
                .font(AppTypography.badge)
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var permissionBanner: some View {
        CardSurface(padding: 14, cornerRadius: 16, borderColor: ThemeColors.warningAmber.opacity(0.45)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "photo.badge.exclamationmark")
                        .foregroundStyle(ThemeColors.warningAmber)
                        .accessibilityHidden(true)
                    Text(L10n.tr("Photos Access Needed to Scan Your Roll", locale: locale))
                        .font(AppTypography.cardTitle)
                }
                Text(L10n.tr("CleanRoll runs 100% offline. Grant Photos access or explore the built-in Demo Library.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                HStack(spacing: 10) {
                    Button(L10n.tr("Allow Photos Access", locale: locale)) {
                        Task {
                            let status = await scanner.requestPhotosPermission()
                            if status.isReadable {
                                preferences.useDemoLibrary = false
                                scanner.startScan(
                                    preferences: preferences,
                                    storeManager: storeManager,
                                    modelContext: modelContext
                                )
                            } else if let url = URL(string: UIApplication.openSettingsURLString) {
                                await UIApplication.shared.open(url)
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)

                    Button(L10n.tr("Try Demo Library", locale: locale)) {
                        preferences.useDemoLibrary = true
                        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: locale)
                        scanner.startScan(
                            preferences: preferences,
                            storeManager: storeManager,
                            modelContext: modelContext,
                            forceDemo: true
                        )
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var storageRingCard: some View {
        let breakdown = scanner.storageBreakdown
        let usedPct = Int((breakdown.usedFraction * 100.0).rounded())
        let reclaimableText = ByteFormatting.formatCompactMB(breakdown.totalReclaimableBytes)

        return CardSurface(padding: 18, cornerRadius: 22) {
            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(ThemeColors.subtleSurface, lineWidth: 14)

                    Circle()
                        .trim(from: 0, to: CGFloat(breakdown.usedFraction))
                        .stroke(
                            ThemeColors.brandPrimary,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))

                    Circle()
                        .trim(from: 0, to: CGFloat(breakdown.reclaimableFraction))
                        .stroke(
                            ThemeColors.keepEmerald,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))

                    VStack(spacing: 2) {
                        Text("\(usedPct)%")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                        Text(L10n.tr("Used", locale: locale))
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
                .frame(width: 104, height: 104)
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr("Reclaimable Space", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(reclaimableText)
                        .font(AppTypography.heroMetric)
                        .foregroundStyle(ThemeColors.keepEmerald)

                    HStack(spacing: 12) {
                        Label(
                            ByteFormatting.format(breakdown.availableDeviceBytes),
                            systemImage: "internaldrive.fill"
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                        if scanner.allAssets.count > 0 {
                            Text(L10n.tr("%lld items", locale: locale, arguments: [scanner.allAssets.count]))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var scanActionCard: some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(scanner.isScanning ? phaseTitle : L10n.tr("On-Device Library Scan", locale: locale))
                            .font(AppTypography.sectionHeader)
                        Text(scanSubtitle)
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()

                    if scanner.isScanning {
                        Button(L10n.tr("Cancel", locale: locale), role: .destructive) {
                            scanner.cancelScan()
                        }
                        .font(AppTypography.cardTitle)
                        .buttonStyle(.bordered)
                    } else {
                        Button {
                            HapticEngine.impact(.medium)
                            scanner.startScan(
                                preferences: preferences,
                                storeManager: storeManager,
                                modelContext: modelContext
                            )
                        } label: {
                            Label(
                                scanner.lastScanDate == nil
                                    ? L10n.tr("Scan Now", locale: locale)
                                    : L10n.tr("Rescan", locale: locale),
                                systemImage: "arrow.triangle.2.circlepath"
                            )
                            .font(AppTypography.cardTitle)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                if scanner.isScanning {
                    ProgressView(value: scanner.progress, total: 1.0)
                        .tint(ThemeColors.brandPrimary)
                }
            }
        }
    }

    private var phaseTitle: String {
        switch scanner.phase {
        case .loadingAssets: return L10n.tr("Loading Photo Library…", locale: locale)
        case .analyzingPhotos: return L10n.tr("Hashing & Checking Sharpness…", locale: locale)
        case .clustering: return L10n.tr("Grouping Duplicates & Bursts…", locale: locale)
        default: return L10n.tr("Scanning…", locale: locale)
        }
    }

    private var scanSubtitle: String {
        if scanner.isScanning {
            if scanner.totalCount > 0 {
                return L10n.tr(
                    "%lld / %lld items analyzed",
                    locale: locale,
                    arguments: [scanner.scannedCount, scanner.totalCount]
                )
            }
            return L10n.tr("Preparing chunks locally…", locale: locale)
        }
        if let lastScan = scanner.lastScanDate {
            return L10n.tr(
                "Last scan: %@ · Sensitivity: %@",
                locale: locale,
                arguments: [
                    lastScan.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)),
                    preferences.sensitivityPreset.localizedTitle(locale: locale)
                ]
            )
        }
        return L10n.tr("100% offline perceptual hash & sharpness scan.", locale: locale)
    }

    private var categoryBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("Cleanup Opportunities", locale: locale))
                .font(AppTypography.sectionHeader)
                .padding(.horizontal, 4)

            ForEach(CleanerCategory.allCases) { category in
                let count = scanner.count(for: category)
                let bytes = scanner.reclaimableBytes(for: category)
                let accent = ThemeColors.color(for: category)

                Button {
                    HapticEngine.impact(.light)
                    router.openSmartClean(category: category)
                } label: {
                    CardSurface(padding: 14, cornerRadius: 16) {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(accent.opacity(0.14))
                                    .frame(width: 44, height: 44)
                                Image(systemName: category.sfSymbol)
                                    .font(.title3)
                                    .foregroundStyle(accent)
                                    .accessibilityHidden(true)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(category.localizedLongTitle(locale: locale))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("%lld item(s) ready", locale: locale, arguments: [count]))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer()

                            Text(ByteFormatting.formatCompactMB(bytes))
                                .font(AppTypography.monoMetric)
                                .foregroundStyle(bytes > 0 ? accent : ThemeColors.textSecondary)

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.textSecondary)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var lifetimeAndQuotaRow: some View {
        HStack(spacing: 12) {
            CardSurface(padding: 14, cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(L10n.tr("Lifetime Reclaimed", locale: locale), systemImage: "leaf.fill")
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.keepEmerald)
                    Text(ByteFormatting.formatCompactMB(lifetimeReclaimedBytes))
                        .font(AppTypography.screenTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("%lld items cleaned", locale: locale, arguments: [lifetimeCleanedCount]))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            CardSurface(padding: 14, cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        storeManager.isPro
                            ? L10n.tr("Pro Active", locale: locale)
                            : L10n.tr("Free Daily Quota", locale: locale),
                        systemImage: storeManager.isPro ? "checkmark.seal.fill" : "gauge.with.dots.needle.33percent"
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.brandPrimary)

                    Text(
                        storeManager.isPro
                            ? L10n.tr("Unlimited", locale: locale)
                            : "\(storeManager.remainingFreeDeletionsToday)/\(AppConstants.freeDailyDeleteLimit)"
                    )
                    .font(AppTypography.screenTitle)
                    .foregroundStyle(ThemeColors.textPrimary)

                    Text(
                        storeManager.isPro
                            ? L10n.tr("All features unlocked", locale: locale)
                            : L10n.tr("Rescue is always free", locale: locale)
                    )
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
