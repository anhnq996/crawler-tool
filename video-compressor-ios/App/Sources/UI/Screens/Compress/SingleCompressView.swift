import Photos
import PhotosUI
import SwiftData
import SwiftUI

public struct SingleCompressView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager
    @Environment(VideoCompressionEngine.self) private var engine

    @State private var selectedPickerItem: PhotosPickerItem? = nil
    @State private var sourceURL: URL? = nil
    @State private var inspection: VideoInspectionMetadata? = nil
    @State private var isPreparingSource = false

    @State private var selectedPreset: CompressionPreset = .balancedHEVC
    @State private var selectedCodec: VideoCodecChoice = .hevc
    @State private var selectedResolutionScale: ResolutionScaleOption = .original
    @State private var selectedFrameRateCap: FrameRateCapOption = .original
    @State private var customTargetMB: Double = AppConstants.defaultCustomTargetMB
    @State private var preserveMetadata: Bool = true
    @State private var stripAudio: Bool = false

    @State private var compressionResult: CompressionResult? = nil
    @State private var insertedRecord: CompressionJobRecord? = nil
    @State private var isSavedToPhotos = false
    @State private var isSavingToPhotos = false

    @State private var shareFileURL: URL? = nil
    @State private var shareFileIsOwnedCopy = false

    @State private var statusBannerMessage: String? = nil
    @State private var isErrorBanner = false
    @State private var didInitializeDefaults = false

    public init() {}

    private var activeSettings: CompressionSettings {
        let canCustomize = storeManager.canCustomizeCodecAndResolution()
        return CompressionSettings(
            preset: selectedPreset,
            codec: canCustomize ? selectedCodec : selectedPreset.defaultCodec,
            resolutionScale: canCustomize ? selectedResolutionScale : selectedPreset.defaultResolutionScale,
            frameRateCap: canCustomize ? selectedFrameRateCap : selectedPreset.defaultFrameRateCap,
            customTargetMB: customTargetMB,
            preserveMetadata: preserveMetadata,
            useCleanAudioBitrate: preferences.useCleanAudioBitrate,
            stripAudio: stripAudio
        )
    }

    private var alignedOutputDimensions: AlignedDimensions? {
        guard let inspection else { return nil }
        return BitrateCalculator.alignedDimensions(
            sourceWidth: inspection.naturalWidth,
            sourceHeight: inspection.naturalHeight,
            scaleOption: activeSettings.resolutionScale
        )
    }

    private var liveEstimate: BitrateEstimate? {
        guard let inspection else { return nil }
        return BitrateCalculator.estimate(
            sourceBytes: inspection.fileSizeBytes,
            durationSeconds: inspection.durationSeconds,
            sourceVideoBitrateBps: inspection.estimatedDataRateBps > 0 ? inspection.estimatedDataRateBps : nil,
            settings: activeSettings,
            hasAudio: inspection.hasAudioTrack
        )
    }

    public var body: some View {
        let _ = preferences.selectedLanguageCode

        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let statusBannerMessage {
                            statusBanner(message: statusBannerMessage, isError: isErrorBanner)
                        }

                        sourcePickerCard

                        if let inspection {
                            metadataAndEstimateCard(inspection: inspection)
                        }

                        presetsCard

                        if storeManager.canCustomizeCodecAndResolution() {
                            advancedOptionsCard
                        } else {
                            proOptionsTeaserCard
                        }

                        metadataOptionsCard

                        if engine.isCompressing {
                            progressCard
                        } else {
                            compressButtonSection
                        }

                        if let result = compressionResult {
                            resultCard(result: result)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L10n.tr("ClipSlim"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        HapticEngine.impact(.light)
                        router.activeSheet = .presetGuide
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel(L10n.tr("Preset Guide"))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    if !storeManager.isPro {
                        Button(L10n.tr("Pro")) {
                            HapticEngine.impact(.light)
                            router.presentPaywall()
                        }
                        .font(AppTypography.badge)
                        .buttonStyle(.borderedProminent)
                    } else {
                        StatusPillBadge(text: L10n.tr("PRO"), color: ThemeColors.savingsEmerald)
                    }
                }
            }
            .onAppear {
                initializeDefaultsIfNeeded()
                handlePendingRouterActions()
            }
            .onChange(of: selectedPickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await loadPickedVideo(item: newItem)
                }
            }
            .onChange(of: router.pendingAutoGenerateSample) { _, shouldGenerate in
                if shouldGenerate {
                    handlePendingRouterActions()
                }
            }
            .onChange(of: router.pendingPresetDeepLink) { _, newPreset in
                if newPreset != nil {
                    handlePendingRouterActions()
                }
            }
            .onChange(of: preferences.preserveMetadata) { _, newValue in
                preserveMetadata = newValue
            }
            .onChange(of: preferences.stripAudio) { _, newValue in
                stripAudio = newValue
            }
            .sheet(isPresented: Binding(
                get: { shareFileURL != nil },
                set: { isPresented in
                    if !isPresented {
                        cleanupShareTempFile()
                    }
                }
            )) {
                if let shareFileURL {
                    ShareSheet(items: [shareFileURL]) {
                        cleanupShareTempFile()
                    }
                }
            }
        }
    }

    private var sourcePickerCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("Select Video"))
                            .font(AppTypography.sectionHeader)
                        Text(L10n.tr("100% on-device compression · Zero uploads"))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                    if sourceURL != nil && !engine.isCompressing {
                        Button(L10n.tr("Clear")) {
                            HapticEngine.impact(.light)
                            clearWorkspace()
                        }
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.statusError)
                    }
                }

                HStack(spacing: 10) {
                    PhotosPicker(
                        selection: $selectedPickerItem,
                        matching: .videos,
                        photoLibrary: .shared()
                    ) {
                        Label(L10n.tr("Choose from Photos"), systemImage: "photo.on.rectangle.angled")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isPreparingSource || engine.isCompressing)

                    Button {
                        HapticEngine.impact(.light)
                        Task {
                            await generateSimulatorSample()
                        }
                    } label: {
                        Label(L10n.tr("Sample Clip"), systemImage: "wand.and.stars")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isPreparingSource || engine.isCompressing)
                }

                if isPreparingSource {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(L10n.tr("Loading and inspecting video..."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    .padding(.top, 2)
                } else if inspection == nil {
                    Button {
                        HapticEngine.impact(.light)
                        Task {
                            await generateSimulatorSample()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.rectangle.fill")
                                .foregroundStyle(ThemeColors.brandAccent)
                            Text(L10n.tr("Generate Simulator Sample Video"))
                                .font(AppTypography.caption.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        .padding(12)
                        .background(ThemeColors.elevatedSurface.opacity(0.7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isPreparingSource || engine.isCompressing)
                }
            }
        }
    }

    private func metadataAndEstimateCard(inspection: VideoInspectionMetadata) -> some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "film")
                        .font(.title3)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .frame(width: 34, height: 34)
                        .background(ThemeColors.brandPrimary.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(inspection.fileName)
                            .font(AppTypography.cardTitle)
                            .lineLimit(1)
                        Text(
                            L10n.tr(
                                "%@ · %@ · %@ · %@ fps",
                                inspection.resolutionLabel,
                                ByteFormatting.formatDuration(inspection.durationSeconds),
                                inspection.codecName,
                                String(Int(max(1, inspection.nominalFrameRate.rounded())))
                            )
                        )
                        .font(AppTypography.monoMetric)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }

                if let estimate = liveEstimate {
                    Divider()

                    HStack(spacing: 12) {
                        metricColumn(
                            title: L10n.tr("Original"),
                            value: ByteFormatting.formatBytes(inspection.fileSizeBytes, locale: preferences.effectiveLocale),
                            subtitle: inspection.resolutionLabel,
                            valueColor: ThemeColors.textPrimary
                        )

                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(ThemeColors.brandAccent)

                        metricColumn(
                            title: L10n.tr("Estimated"),
                            value: ByteFormatting.formatBytes(estimate.estimatedOutputBytes, locale: preferences.effectiveLocale),
                            subtitle: alignedOutputDimensions?.label ?? inspection.resolutionLabel,
                            valueColor: ThemeColors.brandPrimary
                        )

                        Spacer(minLength: 0)

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(L10n.tr("Est. Saved"))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Text(
                                "-\(ByteFormatting.formatSavingsPercent(estimate.estimatedSavingsPercent, locale: preferences.effectiveLocale))"
                            )
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.savingsEmerald)
                        }
                    }

                    if estimate.clampedToFloor {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(ThemeColors.customAmber)
                            Text(L10n.tr("Target MB is tight for this duration; clamped to safe minimum quality floor."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    } else if estimate.cappedToSource {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundStyle(ThemeColors.savingsEmerald)
                            Text(L10n.tr("Source clip is already compact; bitrate capped below original to prevent bloat."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private var presetsCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Compression Preset", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Text(selectedPreset.localizedShortName(locale: locale))
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.fromHex(selectedPreset.accentHex))
                }

                VStack(spacing: 8) {
                    ForEach(CompressionPreset.allCases) { preset in
                        let isSelected = selectedPreset == preset
                        let isLocked = !storeManager.canUsePreset(preset)
                        let accent = ThemeColors.fromHex(preset.accentHex)

                        Button {
                            selectPreset(preset)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: preset.sfSymbol)
                                    .font(.headline)
                                    .foregroundStyle(accent)
                                    .frame(width: 30, height: 30)
                                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(preset.localizedTitle(locale: locale))
                                            .font(AppTypography.cardTitle)
                                            .foregroundStyle(ThemeColors.textPrimary)
                                        if isLocked {
                                            StatusPillBadge(text: L10n.tr("PRO", locale: locale), color: ThemeColors.customAmber)
                                        }
                                    }
                                    Text(preset.localizedSubtitle(locale: locale))
                                        .font(AppTypography.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                        .lineLimit(2)
                                }

                                Spacer()

                                Image(systemName: isSelected ? "checkmark.circle.fill" : (isLocked ? "lock.fill" : "circle"))
                                    .font(.title3)
                                    .foregroundStyle(
                                        isSelected ? ThemeColors.brandPrimary : (isLocked ? ThemeColors.customAmber : ThemeColors.textSecondary.opacity(0.5))
                                    )
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? accent.opacity(0.10) : ThemeColors.elevatedSurface.opacity(0.55))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isSelected ? accent : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
        }
    }

    private var advancedOptionsCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.tr("Pro Custom Controls"))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    StatusPillBadge(text: L10n.tr("PRO"), color: ThemeColors.customAmber)
                }

                if selectedPreset == .customTargetMB {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Target File Size"))
                                .font(AppTypography.cardTitle)
                            Spacer()
                            Text(L10n.tr("%d MB", Int(customTargetMB.rounded())))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(ThemeColors.customAmber)
                        }

                        Slider(
                            value: $customTargetMB,
                            in: AppConstants.customTargetMinMB...AppConstants.customTargetMaxMB,
                            step: 1
                        )
                        .tint(ThemeColors.customAmber)

                        HStack {
                            Text(L10n.tr("%d MB", Int(AppConstants.customTargetMinMB)))
                            Spacer()
                            Text(L10n.tr("%d MB", Int(AppConstants.customTargetMaxMB)))
                        }
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Picker(L10n.tr("Video Codec", locale: locale), selection: $selectedCodec) {
                    ForEach(VideoCodecChoice.allCases) { codec in
                        Text(codec.localizedTitle(locale: locale)).tag(codec)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text(L10n.tr("Resolution", locale: locale))
                        .font(AppTypography.cardTitle)
                    Spacer()
                    Picker(L10n.tr("Resolution", locale: locale), selection: $selectedResolutionScale) {
                        ForEach(ResolutionScaleOption.allCases) { scale in
                            Text(scale.localizedTitle(locale: locale)).tag(scale)
                        }
                    }
                    .pickerStyle(.menu)
                }

                HStack {
                    Text(L10n.tr("Frame Rate", locale: locale))
                        .font(AppTypography.cardTitle)
                    Spacer()
                    Picker(L10n.tr("Frame Rate", locale: locale), selection: $selectedFrameRateCap) {
                        ForEach(FrameRateCapOption.allCases) { fps in
                            Text(fps.localizedTitle(locale: locale)).tag(fps)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
    }

    private var proOptionsTeaserCard: some View {
        Button {
            HapticEngine.impact(.light)
            router.presentPaywall()
        } label: {
            CardSurface(padding: 14, cornerRadius: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.title3)
                        .foregroundStyle(ThemeColors.customAmber)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Custom Codec, Resolution & FPS", locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(
                            L10n.tr(
                                "Unlock Pro (%@ once) for manual HEVC/H.264, 480p–Original scaling & Batch Queue.",
                                locale: locale,
                                arguments: [storeManager.lifetimePriceDisplay]
                            )
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                    StatusPillBadge(text: L10n.tr("PRO", locale: locale), color: ThemeColors.customAmber)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var metadataOptionsCard: some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            VStack(spacing: 10) {
                Toggle(isOn: $preserveMetadata) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Preserve GPS & Creation Date"))
                            .font(AppTypography.cardTitle)
                        Text(L10n.tr("Keeps original capture date and location tags on the compressed clip."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Divider()

                Toggle(isOn: $stripAudio) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Remove Audio Track"))
                            .font(AppTypography.cardTitle)
                        Text(L10n.tr("Mute clip and allocate 100% of target bitrate to video sharpness."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
        }
    }

    private var progressCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(engine.statusMessage.isEmpty ? L10n.tr("Compressing video...") : engine.statusMessage)
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Text(L10n.tr("%d%%", Int((engine.progress * 100).rounded())))
                        .font(AppTypography.monoMetric)
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                ProgressView(value: engine.progress, total: 1.0)
                    .tint(ThemeColors.brandPrimary)

                Button(role: .destructive) {
                    HapticEngine.warning()
                    engine.cancelCurrentCompression()
                } label: {
                    Label(L10n.tr("Cancel Compression"), systemImage: "xmark.circle.fill")
                        .font(AppTypography.cardTitle)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(ThemeColors.statusError.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var compressButtonSection: some View {
        Button {
            HapticEngine.impact(.medium)
            Task {
                await startCompression()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                Text(L10n.tr("Compress Video"))
            }
            .font(AppTypography.sectionHeader)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                (sourceURL == nil || isPreparingSource) ? ThemeColors.textSecondary.opacity(0.35) : ThemeColors.brandPrimary,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
        .disabled(sourceURL == nil || isPreparingSource || engine.isCompressing)
    }

    private func resultCard(result: CompressionResult) -> some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(L10n.tr("Compression Complete"), systemImage: "checkmark.seal.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.savingsEmerald)
                    Spacer()
                    StatusPillBadge(
                        text: "-\(ByteFormatting.formatSavingsPercent(result.savingsPercent, locale: preferences.effectiveLocale))",
                        color: ThemeColors.savingsEmerald
                    )
                }

                HStack(spacing: 12) {
                    metricColumn(
                        title: L10n.tr("Before"),
                        value: ByteFormatting.formatBytes(result.sourceBytes, locale: preferences.effectiveLocale),
                        subtitle: inspection?.resolutionLabel ?? result.resolutionLabel,
                        valueColor: ThemeColors.textSecondary
                    )

                    Image(systemName: "arrow.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ThemeColors.savingsEmerald)

                    metricColumn(
                        title: L10n.tr("After"),
                        value: ByteFormatting.formatBytes(result.outputBytes, locale: preferences.effectiveLocale),
                        subtitle: "\(result.resolutionLabel) · \(result.codec.shortName)",
                        valueColor: ThemeColors.savingsEmerald
                    )

                    Spacer(minLength: 0)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(L10n.tr("Saved"))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        Text(ByteFormatting.formatBytes(result.savedBytes, locale: preferences.effectiveLocale))
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }

                Text(
                    L10n.tr(
                        "Encoded in %@ · %@",
                        locale: locale,
                        arguments: [
                            String(format: "%.1fs", locale: locale, result.elapsedSeconds),
                            result.didPreserveMetadata
                                ? L10n.tr("Metadata preserved", locale: locale)
                                : L10n.tr("Clean metadata", locale: locale)
                        ]
                    )
                )
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.light)
                        Task {
                            await saveResultToPhotos(result: result)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isSavingToPhotos {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: isSavedToPhotos ? "checkmark.circle.fill" : "square.and.arrow.down")
                            }
                            Text(isSavedToPhotos ? L10n.tr("Saved to Photos") : L10n.tr("Save to Photos"))
                        }
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            isSavedToPhotos ? ThemeColors.savingsEmerald : ThemeColors.brandPrimary,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .disabled(isSavingToPhotos || isSavedToPhotos)

                    Button {
                        HapticEngine.impact(.light)
                        prepareShare(result: result)
                    } label: {
                        Label(L10n.tr("Share"), systemImage: "square.and.arrow.up")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }

                Button {
                    HapticEngine.impact(.light)
                    clearWorkspace()
                } label: {
                    Text(L10n.tr("Compress Another Video"))
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
            }
        }
    }

    private func metricColumn(title: String, value: String, subtitle: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            Text(value)
                .font(AppTypography.sectionHeader)
                .foregroundStyle(valueColor)
            Text(subtitle)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    private func statusBanner(message: String, isError: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? ThemeColors.statusError : ThemeColors.savingsEmerald)
            Text(message)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textPrimary)
            Spacer()
            Button {
                statusBannerMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
            .accessibilityLabel(L10n.tr("Dismiss notice", locale: locale))
        }
        .padding(12)
        .background(
            (isError ? ThemeColors.statusError : ThemeColors.savingsEmerald).opacity(0.12),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    private func initializeDefaultsIfNeeded() {
        guard !didInitializeDefaults else { return }
        didInitializeDefaults = true

        let initialPreset = storeManager.canUsePreset(preferences.defaultPreset)
            ? preferences.defaultPreset
            : .balancedHEVC
        let defaults = preferences.currentSettings(for: initialPreset)
        selectedPreset = defaults.preset
        selectedCodec = defaults.codec
        selectedResolutionScale = defaults.resolutionScale
        selectedFrameRateCap = defaults.frameRateCap
        customTargetMB = defaults.customTargetMB
        preserveMetadata = defaults.preserveMetadata
        stripAudio = defaults.stripAudio
    }

    private func selectPreset(_ preset: CompressionPreset) {
        guard storeManager.canUsePreset(preset) else {
            HapticEngine.warning()
            router.presentPaywall()
            return
        }
        HapticEngine.impact(.light)
        let settings = preferences.currentSettings(for: preset)
        selectedPreset = settings.preset
        selectedCodec = settings.codec
        selectedResolutionScale = settings.resolutionScale
        selectedFrameRateCap = settings.frameRateCap
        if let oldOutput = compressionResult?.outputURL {
            PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [oldOutput])
        }
        cleanupShareTempFile()
        compressionResult = nil
        insertedRecord = nil
        isSavedToPhotos = false
    }

    private func handlePendingRouterActions() {
        if let preset = router.pendingPresetDeepLink {
            router.pendingPresetDeepLink = nil
            selectPreset(preset)
        }

        if router.pendingAutoGenerateSample {
            router.pendingAutoGenerateSample = false
            Task {
                await generateSimulatorSample()
            }
        }
    }

    private func loadPickedVideo(item: PhotosPickerItem) async {
        isPreparingSource = true
        statusBannerMessage = nil
        defer {
            isPreparingSource = false
            selectedPickerItem = nil
        }

        do {
            guard let imported = try await item.loadTransferable(type: ImportedMovieFile.self) else {
                isErrorBanner = true
                statusBannerMessage = L10n.tr("Could not load the selected video from Photos.")
                return
            }
            do {
                let meta = try await engine.inspectVideo(at: imported.url)
                replaceSource(url: imported.url, metadata: meta)
            } catch {
                PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [imported.url])
                throw error
            }
        } catch {
            isErrorBanner = true
            statusBannerMessage = error.localizedDescription
        }
    }

    private func generateSimulatorSample() async {
        isPreparingSource = true
        statusBannerMessage = nil
        defer { isPreparingSource = false }

        do {
            let url = try await SampleVideoGenerator.generateSampleVideo(
                durationSeconds: 3.0,
                width: 1280,
                height: 720,
                fps: 30,
                targetBitrateBps: 10_000_000,
                fileNamePrefix: "ClipSlim-Sample"
            )
            let meta = try await engine.inspectVideo(at: url)
            replaceSource(url: url, metadata: meta)
            HapticEngine.success()
        } catch {
            isErrorBanner = true
            statusBannerMessage = error.localizedDescription
        }
    }

    private func replaceSource(url: URL, metadata: VideoInspectionMetadata) {
        var urlsToRemove: [URL] = []
        if let oldSource = sourceURL, oldSource != url {
            urlsToRemove.append(oldSource)
        }
        if let oldOutput = compressionResult?.outputURL {
            urlsToRemove.append(oldOutput)
        }
        PhotoLibraryVideoService.cleanupTemporaryFiles(urls: urlsToRemove)
        cleanupShareTempFile()

        sourceURL = url
        inspection = metadata
        compressionResult = nil
        insertedRecord = nil
        isSavedToPhotos = false
    }

    private func startCompression() async {
        guard let sourceURL else { return }
        statusBannerMessage = nil

        if let previousOutput = compressionResult?.outputURL {
            PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [previousOutput])
        }
        cleanupShareTempFile()
        compressionResult = nil
        insertedRecord = nil
        isSavedToPhotos = false

        do {
            let result = try await engine.compressVideo(sourceURL: sourceURL, settings: activeSettings)
            compressionResult = result

            let record = CompressionJobRecord(
                fileName: inspection?.fileName ?? sourceURL.lastPathComponent,
                preset: result.preset,
                codec: result.codec,
                resolutionLabel: result.resolutionLabel,
                durationSeconds: result.durationSeconds,
                sourceBytes: result.sourceBytes,
                outputBytes: result.outputBytes,
                savedToPhotos: false,
                preservedMetadata: result.didPreserveMetadata,
                isDemoSample: false,
                createdAt: Date()
            )
            modelContext.insert(record)
            try? modelContext.save()
            insertedRecord = record

            if preferences.autoSaveToPhotos {
                await saveResultToPhotos(result: result)
            } else {
                HapticEngine.success()
            }

            VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        } catch is CancellationError {
            isErrorBanner = false
            statusBannerMessage = L10n.tr("Compression cancelled.")
        } catch {
            HapticEngine.error()
            isErrorBanner = true
            statusBannerMessage = error.localizedDescription
        }
    }

    private func saveResultToPhotos(result: CompressionResult) async {
        isSavingToPhotos = true
        defer { isSavingToPhotos = false }

        do {
            try await PhotoLibraryVideoService.saveVideoToPhotoLibrary(at: result.outputURL)
            isSavedToPhotos = true
            insertedRecord?.savedToPhotos = true
            try? modelContext.save()
            HapticEngine.success()
            isErrorBanner = false
            statusBannerMessage = L10n.tr("Compressed video saved to your Photo Library.")
        } catch {
            HapticEngine.error()
            isErrorBanner = true
            statusBannerMessage = error.localizedDescription
        }
    }

    private func prepareShare(result: CompressionResult) {
        cleanupShareTempFile()
        let baseName = ((inspection?.fileName ?? "ClipSlim") as NSString).deletingPathExtension
        let safeBase = baseName
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        let copyURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipSlim-\(safeBase)-\(UUID().uuidString.prefix(4)).mp4")

        do {
            if FileManager.default.fileExists(atPath: copyURL.path) {
                try FileManager.default.removeItem(at: copyURL)
            }
            try FileManager.default.copyItem(at: result.outputURL, to: copyURL)
            shareFileURL = copyURL
            shareFileIsOwnedCopy = true
        } catch {
            shareFileURL = result.outputURL
            shareFileIsOwnedCopy = false
        }
    }

    private func cleanupShareTempFile() {
        if shareFileIsOwnedCopy, let url = shareFileURL {
            PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [url])
        }
        shareFileURL = nil
        shareFileIsOwnedCopy = false
    }

    private func clearWorkspace() {
        var urlsToDelete: [URL] = []
        if let sourceURL { urlsToDelete.append(sourceURL) }
        if let outputURL = compressionResult?.outputURL { urlsToDelete.append(outputURL) }
        PhotoLibraryVideoService.cleanupTemporaryFiles(urls: urlsToDelete)
        cleanupShareTempFile()

        sourceURL = nil
        inspection = nil
        compressionResult = nil
        insertedRecord = nil
        isSavedToPhotos = false
        statusBannerMessage = nil
    }
}
