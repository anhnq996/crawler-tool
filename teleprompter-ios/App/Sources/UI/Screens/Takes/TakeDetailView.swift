import AVFoundation
import AVKit
import SwiftData
import SwiftUI

public struct TakeDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CLStoreManager.self) private var storeManager
    @Environment(CameraRecorderEngine.self) private var cameraEngine

    public let take: RecordingTake

    @State private var player: AVPlayer? = nil
    @State private var showShareSheet: Bool = false
    @State private var statusMessage: String? = nil

    public init(take: RecordingTake) {
        self.take = take
    }

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    videoPlayerCard
                    metadataCard
                    actionButtonsSection
                }
                .padding(16)
            }
        }
        .navigationTitle(take.scriptTitleSnapshot.isEmpty ? L10n.tr("Studio Take", locale: locale) : take.scriptTitleSnapshot)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !take.isDeleted else { return }
            let audioSession = AVAudioSession.sharedInstance()
            try? audioSession.setCategory(.playback, mode: .moviePlayback, options: [])
            try? audioSession.setActive(true)
            if let url = take.localFileURL, take.hasLocalVideoFile {
                player = AVPlayer(url: url)
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
        .sheet(isPresented: $showShareSheet) {
            if let url = take.localFileURL, take.hasLocalVideoFile {
                ShareSheet(items: [url])
            }
        }
        .alert(L10n.tr("CueLens", locale: locale), isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button(L10n.tr("OK", locale: locale), role: .cancel) {}
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private var videoPlayerCard: some View {
        CardSurface(padding: 8, cornerRadius: 20) {
            if let player {
                VideoPlayer(player: player)
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "video.slash")
                        .font(.largeTitle)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(L10n.tr("Video file unavailable on disk.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 220)
            }
        }
    }

    private var metadataCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(spacing: 10) {
                detailRow(label: L10n.tr("Duration", locale: locale), value: take.formattedDuration)
                Divider()
                detailRow(label: L10n.tr("Resolution", locale: locale), value: take.resolution.localizedTitle(locale: locale))
                Divider()
                detailRow(label: L10n.tr("Camera Lens", locale: locale), value: take.cameraPosition.localizedTitle(locale: locale))
                Divider()
                detailRow(
                    label: L10n.tr("Scroll Mode", locale: locale),
                    value: "\(take.scrollMode.localizedTitle(locale: locale)) · \(String(format: "%.1f WPM", take.wpmUsed))"
                )
                Divider()
                detailRow(label: L10n.tr("File Size", locale: locale), value: take.formattedFileSize)
                Divider()
                detailRow(
                    label: L10n.tr("Recorded", locale: locale),
                    value: take.recordedAt.formatted(date: .abbreviated, time: .shortened)
                )
            }
        }
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            Spacer()
            Text(value)
                .font(AppTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)
        }
    }

    private var actionButtonsSection: some View {
        VStack(spacing: 10) {
            if let url = take.localFileURL, take.hasLocalVideoFile {
                Button {
                    Task { @MainActor in
                        let ok = await cameraEngine.exportVideoToPhotos(fileURL: url)
                        if ok {
                            take.savedToPhotos = true
                            try? modelContext.save()
                            statusMessage = L10n.tr("Exported video take to your Photo Library.", locale: locale)
                        } else if let err = cameraEngine.lastErrorMessage {
                            statusMessage = err
                        }
                    }
                } label: {
                    Label(
                        take.savedToPhotos
                            ? L10n.tr("Saved to Photos (Export Again)", locale: locale)
                            : L10n.tr("Save to Photos Library", locale: locale),
                        systemImage: "photo.badge.arrow.down"
                    )
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    showShareSheet = true
                } label: {
                    Label(L10n.tr("Share Video File", locale: locale), systemImage: "square.and.arrow.up")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            Button(role: .destructive) {
                take.deleteLocalVideoFile()
                modelContext.delete(take)
                try? modelContext.save()
                CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                dismiss()
            } label: {
                Label(L10n.tr("Delete Take", locale: locale), systemImage: "trash")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.recordCrimson)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ThemeColors.recordCrimson.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}
