import SwiftData
import SwiftUI

public struct VideoCompressionSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    public let item: PhotoAssetItem

    @State private var selectedPreset: VideoCompressionPreset = .balanced720p
    @State private var isCompressing = false
    @State private var result: VideoCompressionResult? = nil
    @State private var errorMessage: String? = nil

    public init(item: PhotoAssetItem) {
        self.item = item
    }

    private var estimatedBytes: Int64 {
        VideoCompressorService.estimateCompressedSize(
            originalBytes: item.fileSizeBytes,
            preset: selectedPreset
        )
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        videoSummaryCard
                        presetSelectionSection

                        if let result {
                            resultCard(result)
                        } else if let errorMessage {
                            Text(errorMessage)
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.stageCoral)
                                .multilineTextAlignment(.center)
                        }

                        actionButtons
                    }
                    .padding(20)
                }
            }
            .navigationTitle(L10n.tr("Compress Video", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }

    private var videoSummaryCard: some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 14) {
                AssetThumbnailView(item: item, targetSize: CGSize(width: 160, height: 160))
                    .frame(width: 82, height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(AppTypography.cardTitle)
                        .lineLimit(1)
                    Text("\(item.resolutionLabel) · \(item.formattedDuration)")
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(L10n.tr("Current size: %@", locale: locale, arguments: [item.formattedSize]))
                        .font(AppTypography.monoMetric)
                        .foregroundStyle(ThemeColors.stageCoral)
                }
                Spacer()
            }
        }
    }

    private var presetSelectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("On-Device Export Quality", locale: locale))
                .font(AppTypography.sectionHeader)

            ForEach(VideoCompressionPreset.allCases) { preset in
                let isSelected = selectedPreset == preset
                let est = VideoCompressorService.estimateCompressedSize(
                    originalBytes: item.fileSizeBytes,
                    preset: preset
                )

                Button {
                    HapticEngine.impact(.light)
                    selectedPreset = preset
                } label: {
                    CardSurface(
                        padding: 14,
                        cornerRadius: 16,
                        borderColor: isSelected ? ThemeColors.brandPrimary : nil
                    ) {
                        HStack {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textSecondary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.localizedTitle(locale: locale))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("Estimated output: ~%@", locale: locale, arguments: [ByteFormatting.formatCompactMB(est)]))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.keepEmerald)
                            }
                            Spacer()
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(isCompressing)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    private func resultCard(_ result: VideoCompressionResult) -> some View {
        CardSurface(padding: 14, cornerRadius: 18, borderColor: ThemeColors.keepEmerald.opacity(0.5)) {
            VStack(alignment: .leading, spacing: 8) {
                Label(L10n.tr("Compressed Copy Ready", locale: locale), systemImage: "checkmark.seal.fill")
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.keepEmerald)

                Text(
                    L10n.tr(
                        "Reduced from %@ to %@ (saved %@).",
                        locale: locale,
                        arguments: [
                            ByteFormatting.formatCompactMB(result.originalBytes),
                            ByteFormatting.formatCompactMB(result.compressedBytes),
                            ByteFormatting.formatCompactMB(result.savedBytes)
                        ]
                    )
                )
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textPrimary)

                if !result.isSimulated {
                    Button {
                        scanner.stage(assetIDs: [item.id])
                        dismiss()
                    } label: {
                        Text(L10n.tr("Stage Original Video to Review Bin", locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(ThemeColors.stageCoral, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                HapticEngine.impact(.medium)
                Task {
                    await runCompression()
                }
            } label: {
                HStack(spacing: 8) {
                    if isCompressing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                            .accessibilityHidden(true)
                    }
                    Text(
                        isCompressing
                            ? L10n.tr("Compressing Locally…", locale: locale)
                            : L10n.tr("Compress Locally (~%@)", locale: locale, arguments: [ByteFormatting.formatCompactMB(estimatedBytes)])
                    )
                }
                .font(AppTypography.sectionHeader)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .disabled(isCompressing)

            Text(L10n.tr("Processed 100% locally via Apple AVAssetExportSession. Never uploaded anywhere.", locale: locale))
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private func runCompression() async {
        isCompressing = true
        errorMessage = nil
        defer { isCompressing = false }

        do {
            let output = try await VideoCompressorService.compressItem(item, preset: selectedPreset)
            result = output
            HapticEngine.success()
            if output.isSimulated {
                scanner.updateAssetAfterCompression(
                    assetID: item.id,
                    newFileSizeBytes: output.compressedBytes,
                    preferences: preferences,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
            }
        } catch {
            errorMessage = error.localizedDescription
            HapticEngine.warning()
        }
    }
}
