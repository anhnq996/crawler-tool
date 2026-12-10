import Photos
import PhotosUI
import SwiftData
import SwiftUI

public extension BatchItemStatus {
    var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    func localizedTitle(locale: Locale) -> String {
        switch self {
        case .pending: return L10n.tr("Pending", locale: locale)
        case .inspecting: return L10n.tr("Inspecting", locale: locale)
        case .compressing: return L10n.tr("Compressing", locale: locale)
        case .completed: return L10n.tr("Completed", locale: locale)
        case .failed: return L10n.tr("Failed", locale: locale)
        case .cancelled: return L10n.tr("Cancelled", locale: locale)
        }
    }
}

public struct BatchCompressView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager
    @Environment(VideoCompressionEngine.self) private var engine

    @State private var selectedPickerItems: [PhotosPickerItem] = []
    @State private var queueItems: [BatchQueueItem] = []
    @State private var selectedPreset: CompressionPreset = .balancedHEVC
    @State private var customTargetMB: Double = AppConstants.defaultCustomTargetMB
    @State private var autoSaveToPhotos: Bool = false
    @State private var didInitializeDefaults = false

    @State private var isPreparingQueue = false
    @State private var isRunningBatch = false
    @State private var batchRunnerTask: Task<Void, Never>? = nil
    @State private var isSavingAllToPhotos = false

    @State private var shareFileURL: URL? = nil
    @State private var shareFileIsOwnedCopy = false
    @State private var statusBannerMessage: String? = nil
    @State private var isErrorBanner = false

    public init() {}

    private var completedItems: [BatchQueueItem] {
        queueItems.filter { $0.status == .completed }
    }

    private var pendingItemsCount: Int {
        queueItems.filter { $0.status == .pending || $0.status == .cancelled || $0.status == .failed }.count
    }

    private var totalQueueSourceBytes: Int64 {
        queueItems.reduce(Int64(0)) { $0 + $1.sourceBytes }
    }

    private var totalCompletedSavedBytes: Int64 {
        completedItems.reduce(Int64(0)) { $0 + $1.savedBytes }
    }

    private var totalCompletedSourceBytes: Int64 {
        completedItems.reduce(Int64(0)) { $0 + $1.sourceBytes }
    }

    private var totalCompletedOutputBytes: Int64 {
        completedItems.reduce(Int64(0)) { $0 + $1.outputBytes }
    }

    private var completedSavingsPercent: Double {
        ByteFormatting.savingsPercentage(
            sourceBytes: totalCompletedSourceBytes,
            outputBytes: totalCompletedOutputBytes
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

                        if !storeManager.canUseBatchQueue() {
                            proLockedBannerCard
                        }

                        summaryCard
                        batchControlsCard
                        queueListCard
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L10n.tr("Batch Queue"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !queueItems.isEmpty && !isRunningBatch {
                        Button(L10n.tr("Clear")) {
                            HapticEngine.impact(.light)
                            clearQueue()
                        }
                        .foregroundStyle(ThemeColors.statusError)
                    }
                }
            }
            .onAppear {
                if !didInitializeDefaults {
                    didInitializeDefaults = true
                    selectedPreset = storeManager.canUsePreset(preferences.defaultPreset)
                        ? preferences.defaultPreset
                        : .balancedHEVC
                    customTargetMB = preferences.customTargetMB
                    autoSaveToPhotos = preferences.autoSaveToPhotos
                }
            }
            .onChange(of: selectedPickerItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    await importSelectedVideos(items: newItems)
                }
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

    private var proLockedBannerCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.customAmber)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(L10n.tr("Batch Compression Queue"))
                                .font(AppTypography.sectionHeader)
                            StatusPillBadge(text: L10n.tr("PRO"), color: ThemeColors.customAmber)
                        }
                        Text(L10n.tr("Compress multiple 4K videos in sequence with one preset and track cumulative MB saved."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Button {
                    HapticEngine.impact(.light)
                    router.presentPaywall()
                } label: {
                    Text(
                        L10n.tr(
                            "Unlock Batch Queue — %@ Once",
                            locale: locale,
                            arguments: [storeManager.lifetimePriceDisplay]
                        )
                    )
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private var summaryCard: some View {
        CardSurface {
            HStack(spacing: 12) {
                summaryMetric(
                    title: L10n.tr("Queued"),
                    value: L10n.tr("%d clips", queueItems.count),
                    subtitle: ByteFormatting.formatBytes(totalQueueSourceBytes, locale: preferences.effectiveLocale),
                    color: ThemeColors.textPrimary
                )

                Divider()
                    .frame(height: 44)

                summaryMetric(
                    title: L10n.tr("Completed"),
                    value: "\(completedItems.count)/\(queueItems.count)",
                    subtitle: ByteFormatting.formatSavingsPercent(completedSavingsPercent, locale: preferences.effectiveLocale),
                    color: ThemeColors.brandPrimary
                )

                Divider()
                    .frame(height: 44)

                summaryMetric(
                    title: L10n.tr("Total Saved"),
                    value: ByteFormatting.formatBytes(totalCompletedSavedBytes, locale: preferences.effectiveLocale),
                    subtitle: L10n.tr("On-device"),
                    color: ThemeColors.savingsEmerald
                )
            }
        }
    }

    private var batchControlsCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.tr("Batch Settings"))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Picker(L10n.tr("Preset", locale: locale), selection: $selectedPreset) {
                        ForEach(CompressionPreset.allCases) { preset in
                            Text(preset.localizedTitle(locale: locale)).tag(preset)
                        }
                    }
                    .pickerStyle(.menu)
                    .disabled(isRunningBatch)
                }

                if selectedPreset == .customTargetMB {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.tr("Per-Video Target Size"))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Spacer()
                            Text(L10n.tr("%d MB", Int(customTargetMB.rounded())))
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.customAmber)
                        }
                        Slider(
                            value: $customTargetMB,
                            in: AppConstants.customTargetMinMB...AppConstants.customTargetMaxMB,
                            step: 1
                        )
                        .tint(ThemeColors.customAmber)
                        .disabled(isRunningBatch)
                    }
                }

                Toggle(L10n.tr("Auto-Save Completed Clips to Photos"), isOn: $autoSaveToPhotos)
                    .font(AppTypography.cardTitle)
                    .disabled(isRunningBatch)

                HStack(spacing: 10) {
                    if storeManager.canUseBatchQueue() {
                        PhotosPicker(
                            selection: $selectedPickerItems,
                            maxSelectionCount: 20,
                            matching: .videos,
                            photoLibrary: .shared()
                        ) {
                            Label(L10n.tr("Add Videos"), systemImage: "plus.circle.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(isPreparingQueue || isRunningBatch)
                    } else {
                        Button {
                            HapticEngine.warning()
                            router.presentPaywall()
                        } label: {
                            Label(L10n.tr("Add Videos"), systemImage: "lock.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(ThemeColors.brandPrimary.opacity(0.75), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    Button {
                        if storeManager.canUseBatchQueue() {
                            HapticEngine.impact(.light)
                            Task {
                                await generateSampleQueue()
                            }
                        } else {
                            HapticEngine.warning()
                            router.presentPaywall()
                        }
                    } label: {
                        Label(L10n.tr("Sample Queue"), systemImage: "wand.and.stars")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isPreparingQueue || isRunningBatch)
                }

                if isPreparingQueue {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(L10n.tr("Preparing video queue..."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                if isRunningBatch {
                    Button(role: .destructive) {
                        HapticEngine.warning()
                        cancelBatch()
                    } label: {
                        Label(L10n.tr("Cancel Batch"), systemImage: "xmark.circle.fill")
                            .font(AppTypography.sectionHeader)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(ThemeColors.statusError.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                } else if !queueItems.isEmpty && pendingItemsCount > 0 {
                    Button {
                        if storeManager.canUseBatchQueue() {
                            HapticEngine.impact(.medium)
                            startBatchCompression()
                        } else {
                            router.presentPaywall()
                        }
                    } label: {
                        Label(L10n.tr("Start Batch (%d)", pendingItemsCount), systemImage: "play.fill")
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                engine.isCompressing ? ThemeColors.textSecondary.opacity(0.35) : ThemeColors.savingsEmerald,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                    }
                    .disabled(engine.isCompressing || isPreparingQueue)
                }

                if !completedItems.isEmpty && !isRunningBatch {
                    Button {
                        HapticEngine.impact(.light)
                        Task {
                            await saveAllCompletedToPhotos()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isSavingAllToPhotos {
                                ProgressView()
                            } else {
                                Image(systemName: "square.and.arrow.down.on.square")
                            }
                            Text(L10n.tr("Save All Completed (%d) to Photos", completedItems.count))
                        }
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(ThemeColors.brandPrimary.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .disabled(isSavingAllToPhotos)
                }
            }
        }
    }

    private var queueListCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.tr("Queue Items"))
                    .font(AppTypography.sectionHeader)

                if queueItems.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.largeTitle)
                            .foregroundStyle(ThemeColors.textSecondary.opacity(0.6))
                        Text(L10n.tr("Your batch queue is empty.", locale: locale))
                            .font(AppTypography.cardTitle)
                        Text(L10n.tr("Select multiple videos from Photos or tap Sample Queue to test 3-clip batch compression in Simulator."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    VStack(spacing: 10) {
                        ForEach(queueItems) { item in
                            queueRow(item: item)
                        }
                    }
                }
            }
        }
    }

    private func queueRow(item: BatchQueueItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.fileName)
                        .font(AppTypography.cardTitle)
                        .lineLimit(1)
                    if let meta = item.metadata {
                        Text(
                            L10n.tr(
                                "%@ · %@ · %@",
                                meta.resolutionLabel,
                                ByteFormatting.formatDuration(meta.durationSeconds),
                                ByteFormatting.formatBytes(meta.fileSizeBytes, locale: preferences.effectiveLocale)
                            )
                        )
                        .font(AppTypography.monoMetric)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Spacer()

                StatusPillBadge(text: item.status.localizedTitle(locale: locale), color: badgeColor(for: item.status))
            }

            if item.status == .compressing {
                ProgressView(value: engine.progress, total: 1.0)
                    .tint(ThemeColors.brandPrimary)
            } else if item.status == .completed {
                HStack {
                    Text(
                        L10n.tr(
                            "%@ → %@ (-%@)",
                            ByteFormatting.formatBytes(item.sourceBytes, locale: preferences.effectiveLocale),
                            ByteFormatting.formatBytes(item.outputBytes, locale: preferences.effectiveLocale),
                            ByteFormatting.formatBytes(item.savedBytes, locale: preferences.effectiveLocale)
                        )
                    )
                    .font(AppTypography.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.savingsEmerald)

                    Spacer()

                    if let outputURL = item.outputURL {
                        Button {
                            prepareShare(outputURL: outputURL, fileName: item.fileName)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        .accessibilityLabel(L10n.tr("Share compressed video", locale: locale))
                    }
                }
            } else if let error = item.errorMessage {
                Text(error)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.statusError)
            }

            if !isRunningBatch {
                HStack {
                    Spacer()
                    Button(L10n.tr("Remove"), role: .destructive) {
                        removeItem(item)
                    }
                    .font(AppTypography.caption)
                }
            }
        }
        .padding(12)
        .background(ThemeColors.elevatedSurface.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func summaryMetric(title: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            Text(value)
                .font(AppTypography.sectionHeader)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func badgeColor(for status: BatchItemStatus) -> Color {
        switch status {
        case .pending: return ThemeColors.textSecondary
        case .inspecting, .compressing: return ThemeColors.brandPrimary
        case .completed: return ThemeColors.savingsEmerald
        case .failed: return ThemeColors.statusError
        case .cancelled: return ThemeColors.customAmber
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

    private func importSelectedVideos(items: [PhotosPickerItem]) async {
        isPreparingQueue = true
        statusBannerMessage = nil
        defer {
            isPreparingQueue = false
            selectedPickerItems = []
        }

        var added = 0
        for pickerItem in items {
            do {
                guard let imported = try await pickerItem.loadTransferable(type: ImportedMovieFile.self) else {
                    continue
                }
                do {
                    let metadata = try await engine.inspectVideo(at: imported.url)
                    let queueItem = BatchQueueItem(
                        sourceURL: imported.url,
                        fileName: metadata.fileName,
                        metadata: metadata,
                        status: .pending
                    )
                    queueItems.append(queueItem)
                    added += 1
                } catch {
                    PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [imported.url])
                    throw error
                }
            } catch {
                isErrorBanner = true
                statusBannerMessage = error.localizedDescription
            }
        }

        if added > 0 {
            HapticEngine.success()
        }
    }

    private func generateSampleQueue() async {
        isPreparingQueue = true
        statusBannerMessage = nil
        defer { isPreparingQueue = false }

        let durations: [Double] = [2.0, 3.0, 4.0]
        var generatedCount = 0
        for (index, dur) in durations.enumerated() {
            do {
                let url = try await SampleVideoGenerator.generateSampleVideo(
                    durationSeconds: dur,
                    width: 1280,
                    height: 720,
                    fps: 30,
                    targetBitrateBps: 9_000_000,
                    fileNamePrefix: "ClipSlim-Batch-\(index + 1)"
                )
                do {
                    let metadata = try await engine.inspectVideo(at: url)
                    let item = BatchQueueItem(
                        sourceURL: url,
                        fileName: metadata.fileName,
                        metadata: metadata,
                        status: .pending
                    )
                    queueItems.append(item)
                    generatedCount += 1
                } catch {
                    PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [url])
                    throw error
                }
            } catch {
                isErrorBanner = true
                statusBannerMessage = error.localizedDescription
                break
            }
        }
        if generatedCount > 0 && statusBannerMessage == nil {
            HapticEngine.success()
        }
    }

    private func startBatchCompression() {
        guard !isRunningBatch, !engine.isCompressing else { return }
        isRunningBatch = true
        statusBannerMessage = nil

        let settings = preferences.currentSettings(for: selectedPreset)
        let effectiveSettings = CompressionSettings(
            preset: selectedPreset,
            codec: settings.codec,
            resolutionScale: settings.resolutionScale,
            frameRateCap: settings.frameRateCap,
            customTargetMB: customTargetMB,
            preserveMetadata: preferences.preserveMetadata,
            useCleanAudioBitrate: preferences.useCleanAudioBitrate,
            stripAudio: preferences.stripAudio
        )

        batchRunnerTask = Task {
            defer {
                isRunningBatch = false
                batchRunnerTask = nil
            }

            let indices = queueItems.indices
            for idx in indices {
                if Task.isCancelled { break }
                guard queueItems.indices.contains(idx) else { continue }
                guard queueItems[idx].status == .pending || queueItems[idx].status == .cancelled || queueItems[idx].status == .failed else {
                    continue
                }

                if let staleOutput = queueItems[idx].outputURL {
                    PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [staleOutput])
                    queueItems[idx].outputURL = nil
                }

                queueItems[idx].status = .compressing
                queueItems[idx].errorMessage = nil

                do {
                    let result = try await engine.compressVideo(
                        sourceURL: queueItems[idx].sourceURL,
                        settings: effectiveSettings
                    )
                    queueItems[idx].status = .completed
                    queueItems[idx].progress = 1.0
                    queueItems[idx].outputURL = result.outputURL
                    queueItems[idx].outputBytes = result.outputBytes

                    var savedFlag = false
                    if autoSaveToPhotos {
                        if (try? await PhotoLibraryVideoService.saveVideoToPhotoLibrary(at: result.outputURL)) != nil {
                            savedFlag = true
                        }
                    }

                    let record = CompressionJobRecord(
                        fileName: queueItems[idx].fileName,
                        preset: result.preset,
                        codec: result.codec,
                        resolutionLabel: result.resolutionLabel,
                        durationSeconds: result.durationSeconds,
                        sourceBytes: result.sourceBytes,
                        outputBytes: result.outputBytes,
                        savedToPhotos: savedFlag,
                        preservedMetadata: result.didPreserveMetadata,
                        isDemoSample: false,
                        createdAt: Date()
                    )
                    modelContext.insert(record)
                    try? modelContext.save()
                    VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                } catch is CancellationError {
                    queueItems[idx].status = .cancelled
                    break
                } catch {
                    queueItems[idx].status = .failed
                    queueItems[idx].errorMessage = error.localizedDescription
                }
            }

            if !Task.isCancelled {
                HapticEngine.success()
                isErrorBanner = false
                statusBannerMessage = L10n.tr(
                    "Batch finished: %d clip(s) compressed, %@ saved.",
                    completedItems.count,
                    ByteFormatting.formatBytes(totalCompletedSavedBytes, locale: preferences.effectiveLocale)
                )
            }
        }
    }

    private func cancelBatch() {
        batchRunnerTask?.cancel()
        engine.cancelCurrentCompression()
        isErrorBanner = false
        statusBannerMessage = L10n.tr("Batch compression cancelled.")
    }

    private func saveAllCompletedToPhotos() async {
        isSavingAllToPhotos = true
        defer { isSavingAllToPhotos = false }

        var savedCount = 0
        for item in completedItems {
            guard let url = item.outputURL else { continue }
            do {
                try await PhotoLibraryVideoService.saveVideoToPhotoLibrary(at: url)
                savedCount += 1
            } catch {
                isErrorBanner = true
                statusBannerMessage = error.localizedDescription
                return
            }
        }

        if savedCount > 0 {
            HapticEngine.success()
            isErrorBanner = false
            statusBannerMessage = L10n.tr("Saved %d compressed video(s) to Photos.", savedCount)
        }
    }

    private func removeItem(_ item: BatchQueueItem) {
        var urls: [URL] = [item.sourceURL]
        if let out = item.outputURL { urls.append(out) }
        PhotoLibraryVideoService.cleanupTemporaryFiles(urls: urls)
        queueItems.removeAll { $0.id == item.id }
    }

    private func clearQueue() {
        var urls: [URL] = []
        for item in queueItems {
            urls.append(item.sourceURL)
            if let out = item.outputURL { urls.append(out) }
        }
        PhotoLibraryVideoService.cleanupTemporaryFiles(urls: urls)
        cleanupShareTempFile()
        queueItems.removeAll()
        statusBannerMessage = nil
    }

    private func prepareShare(outputURL: URL, fileName: String) {
        cleanupShareTempFile()
        let baseName = (fileName as NSString).deletingPathExtension
        let safeBase = baseName
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        let copyURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipSlim-\(safeBase)-\(UUID().uuidString.prefix(4)).mp4")

        do {
            if FileManager.default.fileExists(atPath: copyURL.path) {
                try FileManager.default.removeItem(at: copyURL)
            }
            try FileManager.default.copyItem(at: outputURL, to: copyURL)
            shareFileURL = copyURL
            shareFileIsOwnedCopy = true
        } catch {
            shareFileURL = outputURL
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
}
