import SwiftData
import SwiftUI

public struct DashboardView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    @Query(sort: \BabyProfile.createdAt, order: .forward) private var babies: [BabyProfile]

    private enum ActiveSheet: Identifiable {
        case bottle
        case solids
        case pumping
        case manualNursing
        case manualSleep

        var id: Int {
            switch self {
            case .bottle: return 1
            case .solids: return 2
            case .pumping: return 3
            case .manualNursing: return 4
            case .manualSleep: return 5
            }
        }
    }

    @State private var activeSheet: ActiveSheet? = nil
    @State private var undoDiaperToast: DiaperLog? = nil
    @State private var showDiscardNursingConfirm = false
    @State private var showDiscardSleepConfirm = false

    public init() {}

    private var activeBaby: BabyProfile? {
        BabySelectorHelper.resolveActiveBaby(babies: babies, preferredID: preferences.activeBabyID)
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    if let baby = activeBaby {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            let now = context.date
                            VStack(spacing: 16) {
                                babySelectorHeader(baby: baby, now: now)

                                if let undoDiaper = undoDiaperToast, !undoDiaper.isDeleted, undoDiaper.babyID == baby.id {
                                    diaperUndoBanner(diaper: undoDiaper, baby: baby)
                                }

                                nursingTimerCard(baby: baby, now: now)
                                sleepTimerCard(baby: baby, now: now)
                                quickTapActionStrip(baby: baby)
                                wakeWindowAndLastFeedCard(baby: baby, now: now)
                                todaySummaryGrid(baby: baby, now: now)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                    } else {
                        ContentUnavailableView(
                            L10n.tr("No Baby Profile Yet", locale: locale),
                            systemImage: "moon.stars.fill",
                            description: Text(L10n.tr("Add your baby to start tracking feeds, naps, diapers, and WHO growth.", locale: locale))
                        )
                        .padding(.top, 60)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(AppConstants.appName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !storeManager.isPro {
                        Button {
                            HapticEngine.impact(.light)
                            router.presentPaywallSafely()
                        } label: {
                            Text(L10n.tr("Free · 0 Ads", locale: locale))
                                .font(AppTypography.badge)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if let baby = activeBaby {
                            Button {
                                activeSheet = .manualNursing
                            } label: {
                                Label(L10n.tr("Log Past Nursing", locale: locale), systemImage: "clock")
                            }
                            Button {
                                activeSheet = .manualSleep
                            } label: {
                                Label(L10n.tr("Log Past Sleep", locale: locale), systemImage: "moon.zzz")
                            }
                            Button {
                                activeSheet = .bottle
                            } label: {
                                Label(L10n.tr("Log Bottle", locale: locale), systemImage: "drop.fill")
                            }
                            Button {
                                activeSheet = .pumping
                            } label: {
                                Label(L10n.tr("Log Pumping", locale: locale), systemImage: "waveform.path.ecg")
                            }
                            Button {
                                activeSheet = .solids
                            } label: {
                                Label(L10n.tr("Log Solids", locale: locale), systemImage: "fork.knife")
                            }
                            Divider()
                        }
                        Button {
                            handleAddBabyTap()
                        } label: {
                            Label(L10n.tr("Add Baby Profile", locale: locale), systemImage: "plus.circle")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                }
            }
            .sheet(item: $activeSheet) { sheet in
                if let baby = activeBaby {
                    switch sheet {
                    case .bottle:
                        BottleLogSheet(baby: baby)
                    case .solids:
                        SolidLogSheet(baby: baby)
                    case .pumping:
                        PumpingLogSheet(baby: baby)
                    case .manualNursing:
                        ManualNursingSheet(baby: baby)
                    case .manualSleep:
                        ManualSleepSheet(baby: baby)
                    }
                }
            }
            .confirmationDialog(
                L10n.tr("Discard Active Nursing Timer?", locale: locale),
                isPresented: $showDiscardNursingConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Discard Timer", locale: locale), role: .destructive) {
                    if let baby = activeBaby {
                        timerEngine.discardNursing(for: baby.id)
                        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            }
            .confirmationDialog(
                L10n.tr("Discard Active Sleep Timer?", locale: locale),
                isPresented: $showDiscardSleepConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Discard Timer", locale: locale), role: .destructive) {
                    if let baby = activeBaby {
                        timerEngine.discardSleep(for: baby.id)
                        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            }
            .onChange(of: preferences.activeBabyIDString) { _, _ in
                undoDiaperToast = nil
            }
        }
    }

    private func babySelectorHeader(baby: BabyProfile, now: Date) -> some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 12) {
                BabyAvatarBadge(baby: baby, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(baby.displayName)
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(baby.formattedAge(at: now, locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Spacer()

                if babies.count > 1 {
                    Menu {
                        ForEach(babies) { option in
                            Button {
                                HapticEngine.selection()
                                preferences.activeBabyID = option.id
                            } label: {
                                if option.id == baby.id {
                                    Label(option.displayName, systemImage: "checkmark")
                                } else {
                                    Text(option.displayName)
                                }
                            }
                        }
                        Divider()
                        Button {
                            handleAddBabyTap()
                        } label: {
                            Label(L10n.tr("Add Baby", locale: locale), systemImage: "plus")
                        }
                    } label: {
                        Label(L10n.tr("Switch", locale: locale), systemImage: "chevron.up.chevron.down")
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                    }
                } else {
                    Button {
                        handleAddBabyTap()
                    } label: {
                        Label(L10n.tr("Add Baby", locale: locale), systemImage: storeManager.isPro ? "plus" : "lock.fill")
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                    }
                }
            }
        }
    }

    private func diaperUndoBanner(diaper: DiaperLog, baby: BabyProfile) -> some View {
        CardSurface(padding: 12, cornerRadius: 14, borderColor: ThemeColors.diaperSky.opacity(0.45)) {
            HStack(spacing: 10) {
                Image(systemName: diaper.kind.sfSymbol)
                    .foregroundStyle(ThemeColors.diaperSky)
                Text(L10n.tr("Logged %@ diaper", locale: locale, arguments: [diaper.kind.localizedTitle(locale: locale)]))
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Button(L10n.tr("Undo", locale: locale)) {
                    undoLastDiaper(diaper, from: baby)
                }
                .font(AppTypography.captionBold)
                .foregroundStyle(ThemeColors.alertCoral)
                Button {
                    undoDiaperToast = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .accessibilityLabel(L10n.tr("Dismiss", locale: locale))
            }
        }
    }

    private func nursingTimerCard(baby: BabyProfile, now: Date) -> some View {
        let isActive = timerEngine.isNursingActive(for: baby.id)
        let leftSecs = timerEngine.leftSeconds(for: baby.id, at: now)
        let rightSecs = timerEngine.rightSeconds(for: baby.id, at: now)
        let totalSecs = leftSecs + rightSecs

        let lastNursing = baby.feedingLogs
            .filter { $0.feedingType == .nursing }
            .sorted { $0.timestamp > $1.timestamp }
            .first
        let nextRecommended = timerEngine.recommendedNextSide(for: baby.id, fallbackLastSide: lastNursing?.lastSide)

        let activeSide = isActive ? timerEngine.nursing.activeSide : nil
        let isPaused = isActive && timerEngine.nursing.isPaused

        return CardSurface(
            padding: 16,
            cornerRadius: 20,
            borderColor: isActive ? ThemeColors.feedingAmber.opacity(0.6) : nil
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(L10n.tr("Breastfeeding Timer", locale: locale), systemImage: "heart.circle.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.feedingAmber)

                    Spacer()

                    if isActive {
                        Text(BabyDurationFormatting.clockString(seconds: totalSecs))
                            .font(AppTypography.metricValue)
                            .foregroundStyle(ThemeColors.textPrimary)
                    } else {
                        Button {
                            HapticEngine.selection()
                            timerEngine.toggleRecommendedNextSide(for: baby.id, fallbackLastSide: lastNursing?.lastSide)
                        } label: {
                            HStack(spacing: 4) {
                                Text(L10n.tr("Next: %@", locale: locale, arguments: [nextRecommended.localizedTitle(locale: locale)]))
                                Image(systemName: "arrow.left.arrow.right")
                            }
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.feedingAmber)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(ThemeColors.feedingAmber.opacity(0.14), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 12) {
                    nursingSideButton(
                        side: .left,
                        baby: baby,
                        elapsed: leftSecs,
                        isRunningOnThisSide: isActive && !isPaused && activeSide == .left,
                        isPausedOnThisSide: isActive && isPaused && activeSide == .left,
                        isRecommendedNext: !isActive && nextRecommended == .left
                    )

                    nursingSideButton(
                        side: .right,
                        baby: baby,
                        elapsed: rightSecs,
                        isRunningOnThisSide: isActive && !isPaused && activeSide == .right,
                        isPausedOnThisSide: isActive && isPaused && activeSide == .right,
                        isRecommendedNext: !isActive && nextRecommended == .right
                    )
                }

                if isActive {
                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.impact(.light)
                            if isPaused {
                                timerEngine.resumeNursing(for: baby.id)
                            } else {
                                timerEngine.pauseNursing(for: baby.id)
                            }
                            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                        } label: {
                            Label(
                                isPaused ? L10n.tr("Resume", locale: locale) : L10n.tr("Pause", locale: locale),
                                systemImage: isPaused ? "play.fill" : "pause.fill"
                            )
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            finishAndSaveNursing(for: baby)
                        } label: {
                            Label(L10n.tr("Save Feed", locale: locale), systemImage: "checkmark.circle.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(ThemeColors.feedingAmber, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDiscardNursingConfirm = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.alertCoral)
                                .padding(11)
                                .background(ThemeColors.alertCoral.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.tr("Discard Timer", locale: locale))
                    }
                }
            }
        }
    }

    private func nursingSideButton(
        side: BreastSide,
        baby: BabyProfile,
        elapsed: TimeInterval,
        isRunningOnThisSide: Bool,
        isPausedOnThisSide: Bool,
        isRecommendedNext: Bool
    ) -> some View {
        Button {
            HapticEngine.impact(.medium)
            timerEngine.startOrToggleNursing(side: side, babyID: baby.id)
            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        } label: {
            VStack(spacing: 6) {
                HStack {
                    Text(side.shortBadge(locale: locale))
                        .font(.system(.callout, design: .rounded).weight(.bold))
                        .foregroundStyle(isRunningOnThisSide ? .white : ThemeColors.feedingAmber)
                        .frame(width: 28, height: 28)
                        .background(
                            isRunningOnThisSide ? Color.white.opacity(0.24) : ThemeColors.feedingAmber.opacity(0.16),
                            in: Circle()
                        )
                    Spacer()
                    if isRunningOnThisSide {
                        Label(L10n.tr("Active", locale: locale), systemImage: "waveform")
                            .font(AppTypography.badge)
                            .foregroundStyle(.white)
                    } else if isPausedOnThisSide {
                        Text(L10n.tr("Paused", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.feedingAmber)
                    } else if isRecommendedNext {
                        Text(L10n.tr("Start", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.feedingAmber)
                    }
                }

                HStack(alignment: .firstTextBaseline) {
                    Text(side.localizedTitle(locale: locale))
                        .font(AppTypography.cardTitle)
                    Spacer()
                    Text(BabyDurationFormatting.clockString(seconds: elapsed))
                        .font(.system(.headline, design: .rounded).monospacedDigit().weight(.bold))
                }
                .foregroundStyle(isRunningOnThisSide ? .white : ThemeColors.textPrimary)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isRunningOnThisSide ? ThemeColors.feedingAmber : ThemeColors.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isRecommendedNext ? ThemeColors.feedingAmber.opacity(0.75) : Color.clear,
                        lineWidth: 1.5
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func sleepTimerCard(baby: BabyProfile, now: Date) -> some View {
        let isActive = timerEngine.isSleepActive(for: baby.id)
        let elapsed = timerEngine.sleepSeconds(for: baby.id, at: now)
        let isPaused = isActive && timerEngine.sleep.isPaused

        return CardSurface(
            padding: 16,
            cornerRadius: 20,
            borderColor: isActive ? ThemeColors.sleepIndigo.opacity(0.6) : nil
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(L10n.tr("Sleep Tracker", locale: locale), systemImage: "moon.stars.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.sleepIndigo)

                    Spacer()

                    if isActive {
                        Text(BabyDurationFormatting.clockString(seconds: elapsed))
                            .font(AppTypography.metricValue)
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }

                if isActive {
                    Picker(L10n.tr("Sleep Type", locale: locale), selection: Binding(
                        get: { timerEngine.sleep.sleepType },
                        set: { newType in
                            timerEngine.setSleepType(newType, for: baby.id)
                            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                        }
                    )) {
                        ForEach(SleepType.allCases) { option in
                            Text(option.localizedTitle(locale: locale)).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.impact(.light)
                            timerEngine.toggleSleepPause(for: baby.id)
                            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                        } label: {
                            Label(
                                isPaused ? L10n.tr("Resume", locale: locale) : L10n.tr("Pause", locale: locale),
                                systemImage: isPaused ? "play.fill" : "pause.fill"
                            )
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            finishAndSaveSleep(for: baby)
                        } label: {
                            Label(L10n.tr("Wake & Save", locale: locale), systemImage: "sun.max.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(ThemeColors.sleepIndigo, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            showDiscardSleepConfirm = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.alertCoral)
                                .padding(11)
                                .background(ThemeColors.alertCoral.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.tr("Discard Timer", locale: locale))
                    }
                } else {
                    HStack(spacing: 12) {
                        Button {
                            HapticEngine.impact(.medium)
                            timerEngine.startSleep(type: .nap, babyID: baby.id)
                            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                        } label: {
                            Label(L10n.tr("Start Nap", locale: locale), systemImage: "sun.haze.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.sleepIndigo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            HapticEngine.impact(.medium)
                            timerEngine.startSleep(type: .night, babyID: baby.id)
                            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                        } label: {
                            Label(L10n.tr("Start Night", locale: locale), systemImage: "moon.stars.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.sleepIndigo)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.sleepIndigo.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func quickTapActionStrip(baby: BabyProfile) -> some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.tr("1-Tap Quick Log", locale: locale))
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textSecondary)

                HStack(spacing: 10) {
                    quickActionButton(
                        title: L10n.tr("Bottle", locale: locale),
                        symbol: "drop.fill",
                        color: ThemeColors.feedingAmber
                    ) {
                        activeSheet = .bottle
                    }
                    quickActionButton(
                        title: L10n.tr("Wet", locale: locale),
                        symbol: "drop.circle.fill",
                        color: ThemeColors.diaperSky
                    ) {
                        logDiaper(kind: .wet, baby: baby)
                    }
                    quickActionButton(
                        title: L10n.tr("Dirty", locale: locale),
                        symbol: "leaf.circle.fill",
                        color: ThemeColors.diaperSky
                    ) {
                        logDiaper(kind: .dirty, baby: baby)
                    }
                    quickActionButton(
                        title: L10n.tr("Mixed", locale: locale),
                        symbol: "sparkles.rectangle.stack.fill",
                        color: ThemeColors.diaperSky
                    ) {
                        logDiaper(kind: .mixed, baby: baby)
                    }
                    quickActionButton(
                        title: L10n.tr("Pump", locale: locale),
                        symbol: "waveform.path.ecg",
                        color: ThemeColors.pumpingRose
                    ) {
                        activeSheet = .pumping
                    }
                }
            }
        }
    }

    private func quickActionButton(title: String, symbol: String, color: Color, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.impact(.light)
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.headline)
                    .foregroundStyle(color)
                Text(title)
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func wakeWindowAndLastFeedCard(baby: BabyProfile, now: Date) -> some View {
        let ageDays = baby.ageInDays(at: now)
        let window = WHOGrowthCalculator.wakeWindowMinutes(ageDays: ageDays)
        let latestSleepEnd = baby.sleepSessions.sorted { $0.endedAt > $1.endedAt }.first?.endedAt
        let isSleeping = timerEngine.isSleepActive(for: baby.id) && timerEngine.sleep.isRunning
        let latestFeed = baby.feedingLogs.sorted { $0.timestamp > $1.timestamp }.first

        let awakeMinutes = latestSleepEnd.map { max(0, Int(now.timeIntervalSince($0) / 60.0)) } ?? 0
        let progress = window.max > 0 ? min(1.0, Double(awakeMinutes) / Double(window.max)) : 0

        let statusText: String
        let statusColor: Color
        if isSleeping {
            statusText = L10n.tr("Sleeping now", locale: locale)
            statusColor = ThemeColors.sleepIndigo
        } else if latestSleepEnd == nil {
            statusText = L10n.tr("Target %lld–%lld min", locale: locale, arguments: [window.min, window.max])
            statusColor = ThemeColors.textSecondary
        } else if awakeMinutes < window.min {
            let rem = window.min - awakeMinutes
            statusText = L10n.tr("Nap window in %@", locale: locale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(rem, locale: locale)])
            statusColor = ThemeColors.growthEmerald
        } else if awakeMinutes <= window.max {
            let rem = window.max - awakeMinutes
            statusText = L10n.tr("Nap sweet spot · %@ left", locale: locale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(rem, locale: locale)])
            statusColor = ThemeColors.feedingAmber
        } else {
            let over = awakeMinutes - window.max
            statusText = L10n.tr("Past window by %@", locale: locale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(over, locale: locale)])
            statusColor = ThemeColors.alertCoral
        }

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(L10n.tr("Wake Window", locale: locale), systemImage: "sun.min.fill")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text(statusText)
                        .font(AppTypography.captionBold)
                        .foregroundStyle(statusColor)
                }

                if !isSleeping, latestSleepEnd != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: progress)
                            .tint(statusColor)
                        HStack {
                            Text(L10n.tr("Awake: %@", locale: locale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(awakeMinutes, locale: locale)]))
                            Spacer()
                            Text(L10n.tr("Ideal: %lld–%lld min", locale: locale, arguments: [window.min, window.max]))
                        }
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Divider()

                HStack {
                    Label(L10n.tr("Last Feed", locale: locale), systemImage: "fork.knife.circle")
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Spacer()
                    if let latestFeed {
                        let rel = BabyDurationFormatting.relativeElapsed(since: latestFeed.timestamp, at: now, locale: locale)
                        Text("\(latestFeed.summaryText(volumeUnit: preferences.preferredVolumeUnit, locale: locale)) · \(rel)")
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)
                    } else {
                        Text(L10n.tr("No feed logged yet", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
        }
    }

    private func todaySummaryGrid(baby: BabyProfile, now: Date) -> some View {
        let daily = WHOGrowthCalculator.dailySummary(
            feedings: baby.feedingLogs,
            sleeps: baby.sleepSessions,
            diapers: baby.diaperLogs,
            pumpings: baby.pumpingLogs,
            on: now
        )
        let sleepHours = Double(daily.totalSleepSeconds) / 3600.0

        return VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("Today at a Glance", locale: locale))
                .font(AppTypography.sectionHeader)
                .foregroundStyle(ThemeColors.textPrimary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                summaryTile(
                    title: L10n.tr("Feeds Today", locale: locale),
                    value: "\(daily.feedCount)",
                    subtitle: daily.bottleML > 0
                        ? "\(BabyDurationFormatting.compactMinutes(max(60, daily.nursingSeconds), locale: locale)) + \(preferences.preferredVolumeUnit.format(milliliters: daily.bottleML, locale: locale))"
                        : BabyDurationFormatting.compactMinutes(daily.nursingSeconds, locale: locale),
                    color: ThemeColors.feedingAmber
                )
                summaryTile(
                    title: L10n.tr("Sleep Today", locale: locale),
                    value: L10n.tr("%.1fh", locale: locale, arguments: [sleepHours]),
                    subtitle: L10n.tr("Nap %@ · Night %@", locale: locale, arguments: [
                        BabyDurationFormatting.compactMinutes(daily.napSeconds, locale: locale),
                        BabyDurationFormatting.compactMinutes(daily.nightSleepSeconds, locale: locale)
                    ]),
                    color: ThemeColors.sleepIndigo
                )
                summaryTile(
                    title: L10n.tr("Diapers Today", locale: locale),
                    value: "\(daily.totalDiaperCount)",
                    subtitle: L10n.tr("%lld wet · %lld dirty", locale: locale, arguments: [daily.totalWetEquivalent, daily.totalDirtyEquivalent]),
                    color: ThemeColors.diaperSky
                )
                summaryTile(
                    title: L10n.tr("Pumped Today", locale: locale),
                    value: preferences.preferredVolumeUnit.format(milliliters: daily.pumpingML, locale: locale),
                    subtitle: L10n.tr("%lld sessions", locale: locale, arguments: [daily.pumpingCount]),
                    color: ThemeColors.pumpingRose
                )
            }
        }
    }

    private func summaryTile(title: String, value: String, subtitle: String, color: Color) -> some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.textSecondary)
                Text(value)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(color)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @MainActor
    private func handleAddBabyTap() {
        if storeManager.canAddBabyProfile(currentCount: babies.count) {
            router.showAddBabySheet = true
        } else {
            router.presentPaywallSafely()
        }
    }

    @MainActor
    private func finishAndSaveNursing(for baby: BabyProfile) {
        guard let payload = timerEngine.finishNursing(for: baby.id) else { return }
        let log = FeedingLog(
            babyID: baby.id,
            timestamp: payload.startedAt,
            endedAt: payload.endedAt,
            feedingType: .nursing,
            leftDurationSeconds: payload.leftSeconds,
            rightDurationSeconds: payload.rightSeconds,
            lastSide: payload.lastSide,
            baby: baby
        )
        modelContext.insert(log)
        baby.feedingLogs.append(log)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }

    @MainActor
    private func finishAndSaveSleep(for baby: BabyProfile) {
        guard let payload = timerEngine.finishSleep(for: baby.id) else { return }
        let session = SleepSession(
            babyID: baby.id,
            startedAt: payload.startedAt,
            endedAt: payload.endedAt,
            sleepType: payload.sleepType,
            durationSeconds: payload.durationSeconds,
            baby: baby
        )
        modelContext.insert(session)
        baby.sleepSessions.append(session)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }

    @MainActor
    private func logDiaper(kind: DiaperKind, baby: BabyProfile) {
        let log = DiaperLog(
            babyID: baby.id,
            timestamp: Date(),
            kind: kind,
            baby: baby
        )
        modelContext.insert(log)
        baby.diaperLogs.append(log)
        try? modelContext.save()
        HapticEngine.success()
        undoDiaperToast = log
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }

    @MainActor
    private func undoLastDiaper(_ diaper: DiaperLog, from baby: BabyProfile) {
        guard !diaper.isDeleted else {
            undoDiaperToast = nil
            return
        }
        baby.diaperLogs.removeAll { $0.id == diaper.id }
        modelContext.delete(diaper)
        try? modelContext.save()
        undoDiaperToast = nil
        HapticEngine.warning()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }
}
