import SwiftData
import SwiftUI

public struct TakesLibraryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CLStoreManager.self) private var storeManager
    @Environment(CameraRecorderEngine.self) private var cameraEngine

    @Query(sort: \RecordingTake.recordedAt, order: .reverse)
    private var takes: [RecordingTake]

    @State private var selectedTake: RecordingTake? = nil
    @State private var shareVideoURL: URL? = nil
    @State private var alertMessage: String? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        summaryHeaderCard

                        if takes.isEmpty {
                            emptyStateCard
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(takes) { take in
                                    takeRowCard(for: take)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Takes", locale: locale))
            .navigationDestination(item: $selectedTake) { take in
                TakeDetailView(take: take)
            }
            .onAppear {
                if let pendingID = router.pendingTakeID,
                   let match = takes.first(where: { $0.id == pendingID }) {
                    router.pendingTakeID = nil
                    selectedTake = match
                }
            }
            .sheet(isPresented: Binding(
                get: { shareVideoURL != nil },
                set: { if !$0 { shareVideoURL = nil } }
            )) {
                if let url = shareVideoURL {
                    ShareSheet(items: [url])
                }
            }
            .alert(L10n.tr("CueLens", locale: locale), isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private var summaryHeaderCard: some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.voiceEmerald.opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: "film.stack.fill")
                        .foregroundStyle(ThemeColors.voiceEmerald)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr("%lld Recorded Takes Saved Locally", locale: locale, arguments: [takes.count]))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("Saving, previewing, and exporting your video takes to Photos is always free with zero watermarks.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var emptyStateCard: some View {
        CardSurface(padding: 24, cornerRadius: 20) {
            VStack(spacing: 14) {
                Image(systemName: "video.circle")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)

                Text(L10n.tr("No Recorded Takes Yet", locale: locale))
                    .font(AppTypography.sectionHeader)

                Text(L10n.tr("Open the Studio tab, tap the red Record button, and read your script. Every take saves locally right here.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)

                Button(L10n.tr("Open Studio", locale: locale)) {
                    router.selectedTab = .studio
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func takeRowCard(for take: RecordingTake) -> some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.elevatedSurface)
                            .frame(width: 56, height: 56)
                        Image(systemName: take.hasLocalVideoFile ? "play.circle.fill" : "film")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(take.scriptTitleSnapshot.isEmpty ? L10n.tr("Studio Take", locale: locale) : take.scriptTitleSnapshot)
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)

                        Text(
                            "\(take.formattedDuration) · \(take.resolution.badgeLabel) · \(take.cameraPosition.localizedTitle(locale: locale)) · \(String(format: "%.0f WPM", take.wpmUsed))"
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                        HStack(spacing: 8) {
                            Text(take.recordedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(AppTypography.badge)
                                .foregroundStyle(ThemeColors.textSecondary)

                            if take.savedToPhotos {
                                Label(L10n.tr("In Photos", locale: locale), systemImage: "checkmark.circle.fill")
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.voiceEmerald)
                            }
                            if take.isSimulatedTake {
                                Text(L10n.tr("Demo", locale: locale))
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.cueAmber)
                            }
                        }
                    }

                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    Button {
                        selectedTake = take
                    } label: {
                        Label(L10n.tr("Review", locale: locale), systemImage: "play.rectangle.fill")
                            .font(AppTypography.captionBold)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    if let url = take.localFileURL, take.hasLocalVideoFile {
                        Button {
                            Task { @MainActor in
                                let ok = await cameraEngine.exportVideoToPhotos(fileURL: url)
                                if ok {
                                    take.savedToPhotos = true
                                    try? modelContext.save()
                                    alertMessage = L10n.tr("Saved video take to your Photo Library.", locale: locale)
                                } else if let err = cameraEngine.lastErrorMessage {
                                    alertMessage = err
                                }
                            }
                        } label: {
                            Label(L10n.tr("Photos", locale: locale), systemImage: "square.and.arrow.down")
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            shareVideoURL = url
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.textPrimary)
                                .padding(8)
                                .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.tr("Share Video File", locale: locale))
                    }

                    Button(role: .destructive) {
                        deleteTake(take)
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.recordCrimson)
                            .padding(8)
                            .background(ThemeColors.recordCrimson.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr("Delete Take", locale: locale))
                }
            }
        }
    }

    private func deleteTake(_ take: RecordingTake) {
        take.deleteLocalVideoFile()
        modelContext.delete(take)
        try? modelContext.save()
        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
