import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router
        let _ = preferences.selectedLanguageCode

        TabView(selection: $bindableRouter.selectedTab) {
            SingleCompressView()
                .tabItem {
                    Label(L10n.tr("Compress", locale: locale), systemImage: "film.stack.fill")
                }
                .tag(AppRouter.Tab.compress)

            BatchCompressView()
                .tabItem {
                    Label(L10n.tr("Batch", locale: locale), systemImage: "square.stack.3d.up.fill")
                }
                .tag(AppRouter.Tab.batch)

            CompressionHistoryView()
                .tabItem {
                    Label(L10n.tr("History", locale: locale), systemImage: "chart.bar.doc.horizontal.fill")
                }
                .tag(AppRouter.Tab.history)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(item: $bindableRouter.activeSheet, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) { sheet in
            switch sheet {
            case .privacyPolicy:
                PrivacyInfoSheetView()
            case .presetGuide:
                PresetGuideSheetView(isPro: storeManager.isPro)
            }
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}

public struct PrivacyInfoSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% On-Device Architecture", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("ClipSlim transcodes videos locally on your iPhone using Apple AVFoundation and VideoToolbox. No videos, thumbnails, file names, or metadata ever leave your device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Why Photo Library Access Is Requested", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("PhotosPicker grants access strictly to the clips you select, and Save to Photos requests Add-Only permission only when you choose to save compressed results back to your library.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Tracking", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("ClipSlim includes zero ad networks, zero analytics SDKs, and zero remote servers. Compression history is stored solely in SwiftData on your device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct PresetGuideSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router

    let isPro: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(CompressionPreset.allCases) { preset in
                        CardSurface(padding: 14, cornerRadius: 16) {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: preset.sfSymbol)
                                    .font(.title3)
                                    .foregroundStyle(ThemeColors.fromHex(preset.accentHex))
                                    .frame(width: 28)

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(preset.localizedTitle(locale: locale))
                                            .font(AppTypography.sectionHeader)
                                        if preset.requiresPro {
                                            StatusPillBadge(text: L10n.tr("PRO", locale: locale), color: ThemeColors.customAmber)
                                        } else {
                                            StatusPillBadge(text: L10n.tr("FREE", locale: locale), color: ThemeColors.savingsEmerald)
                                        }
                                    }

                                    Text(preset.localizedSubtitle(locale: locale))
                                        .font(AppTypography.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)

                                    Text(
                                        L10n.tr(
                                            "Default: %@ · %@ · %@",
                                            locale: locale,
                                            arguments: [
                                                preset.defaultCodec.shortName,
                                                preset.defaultResolutionScale.localizedTitle(locale: locale),
                                                preset.defaultFrameRateCap.localizedTitle(locale: locale)
                                            ]
                                        )
                                    )
                                    .font(AppTypography.monoMetric)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                }

                                Spacer(minLength: 0)
                            }
                        }
                    }

                    if !isPro {
                        Button {
                            HapticEngine.impact(.light)
                            router.pendingPaywallAfterSheetDismiss = true
                            dismiss()
                        } label: {
                            Text(L10n.tr("Unlock Custom Target MB & Batch Queue", locale: locale))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Preset Guide", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}
