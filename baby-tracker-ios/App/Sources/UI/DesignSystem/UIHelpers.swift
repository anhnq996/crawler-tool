import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

@MainActor
public enum BabySelectorHelper {
    public static func resolveActiveBaby(
        babies: [BabyProfile],
        preferredID: UUID?
    ) -> BabyProfile? {
        if let preferredID, let match = babies.first(where: { $0.id == preferredID }) {
            return match
        }
        return babies.first(where: \.isPrimary) ?? babies.first
    }
}

@MainActor
public enum CNSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext?,
        timerEngine: BabyTimerEngine = .shared
    ) {
        pendingSyncTask?.cancel()

        let descriptor = FetchDescriptor<BabyProfile>(
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        let babies = (try? modelContext?.fetch(descriptor)) ?? []
        let activeBaby = BabySelectorHelper.resolveActiveBaby(babies: babies, preferredID: preferences.activeBabyID)

        if let activeBaby, preferences.activeBabyID != activeBaby.id {
            preferences.activeBabyID = activeBaby.id
        }

        let locale = preferences.effectiveLocale
        let now = Date()

        let snapshot: WidgetSnapshot
        var reminderInput: BabyReminderScheduleInput? = nil

        if let baby = activeBaby {
            let feedings = baby.feedingLogs.sorted { $0.timestamp > $1.timestamp }
            let sleeps = baby.sleepSessions.sorted { $0.endedAt > $1.endedAt }
            let diapers = baby.diaperLogs.sorted { $0.timestamp > $1.timestamp }
            let pumpings = baby.pumpingLogs.sorted { $0.timestamp > $1.timestamp }

            let latestFeed = feedings.first
            let lastSleepEndedAt = sleeps.first?.endedAt
            let ageDays = baby.ageInDays(at: now)
            let wakeWindow = WHOGrowthCalculator.wakeWindowMinutes(ageDays: ageDays)
            let daily = WHOGrowthCalculator.dailySummary(
                feedings: feedings,
                sleeps: sleeps,
                diapers: diapers,
                pumpings: pumpings,
                on: now
            )

            let nursingRunning = timerEngine.isNursingActive(for: baby.id) && timerEngine.nursing.isRunning
            let sleepRunning = timerEngine.isSleepActive(for: baby.id) && timerEngine.sleep.isRunning

            snapshot = WidgetSnapshot(
                babyID: baby.id,
                babyName: baby.displayName,
                babyAgeLabel: baby.formattedAge(at: now, locale: locale),
                lastFeedAt: latestFeed?.timestamp,
                lastFeedType: latestFeed?.feedingType,
                lastBreastSide: latestFeed?.lastSide,
                lastBottleML: latestFeed?.amountML,
                isNursingTimerRunning: nursingRunning,
                activeNursingSide: nursingRunning ? timerEngine.nursing.activeSide : nil,
                nursingTimerStartedAt: nursingRunning ? timerEngine.nursing.sessionStartedAt : nil,
                isSleepTimerRunning: sleepRunning,
                activeSleepType: sleepRunning ? timerEngine.sleep.sleepType : nil,
                sleepTimerStartedAt: sleepRunning ? timerEngine.sleep.sessionStartedAt : nil,
                lastSleepEndedAt: lastSleepEndedAt,
                wakeWindowMinMinutes: wakeWindow.min,
                wakeWindowMaxMinutes: wakeWindow.max,
                todayFeedCount: daily.feedCount,
                todaySleepMinutes: daily.totalSleepSeconds / 60,
                todayWetCount: daily.totalWetEquivalent,
                todayDirtyCount: daily.totalDirtyEquivalent,
                preferredVolumeUnit: preferences.preferredVolumeUnit,
                isPro: isPro,
                updatedAt: now
            )

            reminderInput = BabyReminderScheduleInput(
                babyID: baby.id,
                babyName: baby.displayName,
                isPro: isPro,
                feedReminderEnabled: preferences.feedReminderEnabled,
                feedIntervalHours: preferences.feedReminderIntervalHours,
                lastFeedAt: latestFeed?.timestamp,
                napReminderEnabled: preferences.napReminderEnabled,
                napLeadMinutes: preferences.napReminderLeadMinutes,
                lastSleepEndedAt: lastSleepEndedAt,
                isCurrentlySleeping: sleepRunning,
                wakeWindowMaxMinutes: wakeWindow.max
            )
        } else {
            snapshot = WidgetSnapshot.empty(isPro: isPro, locale: locale)
        }

        let capturedInput = reminderInput
        pendingSyncTask = Task { @MainActor in
            guard !Task.isCancelled else { return }
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()

            if let capturedInput, capturedInput.isPro, (capturedInput.feedReminderEnabled || capturedInput.napReminderEnabled) {
                _ = await BabyNotificationScheduler.shared.reschedule(input: capturedInput, now: Date(), locale: locale)
            } else {
                await BabyNotificationScheduler.shared.cancelAllReminders()
            }
        }
    }
}

public struct ShareableFileItem: Identifiable {
    public let id = UUID()
    public let url: URL

    public init(url: URL) {
        self.url = url
    }
}

public struct SafariView: UIViewControllerRepresentable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func safeWebURL(_ candidate: URL?) -> URL {
        guard let candidate,
              let scheme = candidate.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = candidate.host,
              !host.isEmpty else {
            return AppConstants.privacyPolicyURL
        }
        return candidate
    }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let validURL = Self.safeWebURL(url)
        let controller = SFSafariViewController(url: validURL)
        controller.dismissButtonStyle = .done
        return controller
    }

    public func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]

    public init(items: [Any]) {
        self.items = items
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.permittedArrowDirections = []
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct BabyAvatarBadge: View {
    public let baby: BabyProfile
    public var size: CGFloat = 34

    public init(baby: BabyProfile, size: CGFloat = 34) {
        self.baby = baby
        self.size = size
    }

    public var body: some View {
        let color = ThemeColors.fromHex(baby.avatarTheme.hex)
        ZStack {
            Circle()
                .fill(color.opacity(0.18))
                .frame(width: size, height: size)
            Text(baby.initials)
                .font(.system(size >= 40 ? .subheadline : .caption, design: .rounded).weight(.bold))
                .minimumScaleFactor(0.7)
                .foregroundStyle(color)
        }
    }
}

public struct CribNotePrivacySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("On-Device Baby Privacy", locale: locale))
                        .font(AppTypography.screenTitle)
                    Text(L10n.tr("CribNote stores all baby profiles, feedings, sleep sessions, diapers, pumping logs, and growth curves strictly in your device's local SwiftData database and App Group container. Zero data is transmitted to external servers, analytics SDKs, or ad networks.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(L10n.tr("When you share a .cribnote Partner Sync Pack or Pediatrician Visit PDF, files are exported only through Apple's system share sheet to the recipient you choose.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(L10n.tr("WHO growth percentiles and wake-window guidance are provided solely for informational tracking and are never used for advertising, profiling, or clinical diagnosis.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) { dismiss() }
                }
            }
        }
    }
}
