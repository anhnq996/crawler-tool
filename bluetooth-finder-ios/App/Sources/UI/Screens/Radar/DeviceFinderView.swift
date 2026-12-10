import SwiftData
import SwiftUI

public struct DeviceFinderView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner
    @Environment(ProximityFeedbackEngine.self) private var feedbackEngine
    @Environment(LocationPinService.self) private var locationPinService
    @Environment(BLEStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\SavedBLEDevice.sortOrder), SortDescriptor(\SavedBLEDevice.createdAt)])
    private var savedDevices: [SavedBLEDevice]

    public let peripheralUUID: UUID
    public let fallbackName: String
    public let fallbackCategory: BLEDeviceCategory
    public let fallbackManufacturer: String
    public let txPowerCalibration: Int
    public let isSimulatedHint: Bool
    public let isPresentedInSheet: Bool

    @State private var isGeigerActive: Bool = true
    @State private var statusBanner: String? = nil
    @State private var showFoundCelebration: Bool = false
    @State private var lastPersistedTelemetryAt: Date = .distantPast
    @State private var hasUnsavedTelemetryChanges: Bool = false
    @State private var didStartLocalSimulator: Bool = false

    public init(
        peripheralUUID: UUID,
        fallbackName: String,
        fallbackCategory: BLEDeviceCategory = .generic,
        fallbackManufacturer: String = "",
        txPowerCalibration: Int = AppConstants.defaultTxPowerDBM,
        isSimulatedHint: Bool = false,
        isPresentedInSheet: Bool = false
    ) {
        self.peripheralUUID = peripheralUUID
        self.fallbackName = fallbackName
        self.fallbackCategory = fallbackCategory
        self.fallbackManufacturer = fallbackManufacturer
        self.txPowerCalibration = txPowerCalibration
        self.isSimulatedHint = isSimulatedHint
        self.isPresentedInSheet = isPresentedInSheet
    }

    private var savedRecord: SavedBLEDevice? {
        savedDevices.first(where: { $0.peripheralUUIDString == peripheralUUID.uuidString })
    }

    private var liveDevice: DiscoveredBLEDevice? {
        if preferences.isDemoModeEnabled || isSimulatedHint {
            return simulatedScanner.device(for: peripheralUUID)
        }
        return bleScanner.device(for: peripheralUUID)
    }

    private var displayName: String {
        savedRecord?.name ?? liveDevice?.name ?? fallbackName
    }

    private var displayCategory: BLEDeviceCategory {
        savedRecord?.category ?? liveDevice?.category ?? fallbackCategory
    }

    private var displayManufacturer: String {
        let mfg = liveDevice?.manufacturerName ?? savedRecord?.manufacturerName ?? fallbackManufacturer
        return mfg.isEmpty ? displayCategory.localizedTitle(locale: locale) : mfg
    }

    private var currentScore: Double {
        liveDevice?.proximityScore ?? 0
    }

    private var currentZone: ProximityZone {
        liveDevice?.proximityZone ?? .cold
    }

    private var zoneColor: Color {
        ThemeColors.color(for: currentZone)
    }

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    if showFoundCelebration {
                        foundCelebrationCard
                    }

                    if let statusBanner {
                        CardSurface(padding: 12, cornerRadius: 14, borderColor: ThemeColors.brandPrimary.opacity(0.35)) {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                    .accessibilityHidden(true)
                                Text(statusBanner)
                                    .font(AppTypography.caption)
                                Spacer()
                            }
                        }
                    }

                    proximityGaugeCard
                    sparklineCard

                    if preferences.isDemoModeEnabled || (liveDevice?.isSimulated ?? isSimulatedHint) {
                        simulatorControlsCard
                    }

                    feedbackControlsCard
                    actionButtonsSection
                }
                .padding(16)
            }
        }
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isPresentedInSheet {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            bleScanner.focusedPeripheralUUID = peripheralUUID
            if preferences.isDemoModeEnabled || isSimulatedHint {
                simulatedScanner.focus(on: peripheralUUID)
                if !simulatedScanner.isRunning {
                    simulatedScanner.start()
                    didStartLocalSimulator = true
                }
            } else if !bleScanner.isScanning {
                bleScanner.startScanning()
            }
            syncGeigerFeedback()
        }
        .onDisappear {
            if bleScanner.focusedPeripheralUUID == peripheralUUID {
                bleScanner.focusedPeripheralUUID = nil
            }
            if didStartLocalSimulator && !preferences.isDemoModeEnabled {
                simulatedScanner.stop()
            }
            didStartLocalSimulator = false
            feedbackEngine.stop()
            if hasUnsavedTelemetryChanges {
                hasUnsavedTelemetryChanges = false
                try? modelContext.save()
                syncWidget()
            }
        }
        .onChange(of: liveDevice?.lastSeenAt) { _, _ in
            syncGeigerFeedback()
            persistLiveTelemetryIfSaved()
        }
        .onChange(of: isGeigerActive) { _, _ in
            syncGeigerFeedback()
        }
        .onChange(of: preferences.geigerAudioEnabled) { _, _ in
            syncGeigerFeedback()
        }
        .onChange(of: preferences.hapticsEnabled) { _, _ in
            syncGeigerFeedback()
        }
    }

    private var foundCelebrationCard: some View {
        CardSurface(padding: 16, cornerRadius: 18, borderColor: ThemeColors.zoneFound.opacity(0.6)) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.zoneFound)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Device Marked as Found!", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.zoneFound)
                    Text(L10n.tr("Sighting logged locally. Keep SignalPing handy whenever your gear goes missing.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer()
            }
        }
    }

    private var proximityGaugeCard: some View {
        CardSurface(padding: 20, cornerRadius: 24) {
            VStack(spacing: 16) {
                HStack {
                    Label(displayManufacturer, systemImage: displayCategory.sfSymbol)
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Spacer()
                    if let liveDevice {
                        trendPill(for: liveDevice.trend)
                    } else {
                        Text(L10n.tr("Waiting for signal…", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.zoneWarm)
                    }
                }

                ZStack {
                    Circle()
                        .stroke(ThemeColors.elevatedSurface, lineWidth: 16)
                        .frame(width: 196, height: 196)
                        .accessibilityHidden(true)

                    Circle()
                        .trim(from: 0, to: CGFloat(min(1.0, max(0.03, currentScore / 100.0))))
                        .stroke(
                            AngularGradient(
                                colors: [ThemeColors.zoneCold, ThemeColors.zoneWarm, ThemeColors.zoneHot, zoneColor],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 16, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 196, height: 196)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.28), value: currentScore)
                        .accessibilityHidden(true)

                    VStack(spacing: 4) {
                        Text("\(Int(currentScore.rounded()))%")
                            .font(AppTypography.distanceHero)
                            .minimumScaleFactor(0.75)
                            .foregroundStyle(ThemeColors.textPrimary)

                        ProximityZoneBadge(zone: currentZone)

                        if let liveDevice {
                            Text(preferences.distanceUnit.formatDistance(meters: liveDevice.estimatedDistanceMeters, locale: locale))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(zoneColor)
                        } else if let savedDist = savedRecord?.lastKnownDistanceMeters {
                            Text(L10n.tr("Last: %@", locale: locale, arguments: [preferences.distanceUnit.formatDistance(meters: savedDist, locale: locale)]))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine)

                HStack(spacing: 14) {
                    metricTile(
                        title: L10n.tr("Filtered RSSI", locale: locale),
                        value: liveDevice.map { L10n.tr("%.1f dBm", locale: locale, arguments: [$0.filteredRSSI]) } ?? "—"
                    )
                    metricTile(
                        title: L10n.tr("Raw RSSI", locale: locale),
                        value: liveDevice.map { L10n.tr("%d dBm", locale: locale, arguments: [$0.rawRSSI]) } ?? (savedRecord?.lastKnownRSSI.map { L10n.tr("%d dBm", locale: locale, arguments: [$0]) } ?? "—")
                    )
                    metricTile(
                        title: L10n.tr("Pings", locale: locale),
                        value: liveDevice.map { "\($0.sightingCount)" } ?? "0"
                    )
                }
            }
        }
    }

    private func metricTile(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(AppTypography.badge)
                .foregroundStyle(ThemeColors.textSecondary)
            Text(value)
                .font(AppTypography.monoMetric.weight(.semibold))
                .foregroundStyle(ThemeColors.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(ThemeColors.elevatedSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func trendPill(for trend: TrendDirection) -> some View {
        let color = ThemeColors.fromHex(trend.accentColorHex)
        return Label(trend.localizedTitle(locale: locale), systemImage: trend.sfSymbol)
            .font(AppTypography.badge)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.15), in: Capsule())
    }

    private var sparklineCard: some View {
        let samples = liveDevice?.rssiHistory ?? []
        return CardSurface(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.tr("Live Signal History (Last 30 Samples)", locale: locale))
                        .font(AppTypography.cardTitle)
                    Spacer()
                    Text(L10n.tr("Kalman Smoothed", locale: locale))
                        .font(AppTypography.badge)
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                if samples.count < 2 {
                    Text(L10n.tr("Collecting live RSSI samples…", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 74)
                } else {
                    Canvas { context, size in
                        let minRSSI = -100.0
                        let maxRSSI = -30.0
                        let span = maxRSSI - minRSSI
                        let stepX = size.width / CGFloat(max(1, samples.count - 1))

                        var linePath = Path()
                        var areaPath = Path()

                        for (idx, sample) in samples.enumerated() {
                            let x = CGFloat(idx) * stepX
                            let clampedY = min(maxRSSI, max(minRSSI, sample.filteredRSSI))
                            let normalizedY = (clampedY - minRSSI) / span
                            let y = size.height - (CGFloat(normalizedY) * (size.height - 10.0) + 5.0)
                            let pt = CGPoint(x: x, y: y)

                            if idx == 0 {
                                linePath.move(to: pt)
                                areaPath.move(to: CGPoint(x: x, y: size.height))
                                areaPath.addLine(to: pt)
                            } else {
                                linePath.addLine(to: pt)
                                areaPath.addLine(to: pt)
                            }
                            if idx == samples.count - 1 {
                                areaPath.addLine(to: CGPoint(x: x, y: size.height))
                                areaPath.closeSubpath()
                            }
                        }

                        context.fill(
                            areaPath,
                            with: .linearGradient(
                                Gradient(colors: [zoneColor.opacity(0.32), zoneColor.opacity(0.02)]),
                                startPoint: .zero,
                                endPoint: CGPoint(x: 0, y: size.height)
                            )
                        )
                        context.stroke(linePath, with: .color(zoneColor), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    }
                    .frame(height: 74)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.tr("Live Signal History (Last 30 Samples)", locale: locale))
                    .accessibilityValue(liveDevice.map { L10n.tr("%.1f dBm", locale: locale, arguments: [$0.filteredRSSI]) } ?? "—")
                }
            }
        }
    }

    private var simulatorControlsCard: some View {
        @Bindable var bindableSim = simulatedScanner

        return CardSurface(padding: 14, cornerRadius: 18, borderColor: ThemeColors.brandPrimary.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(L10n.tr("Demo Distance Simulator", locale: locale), systemImage: "slider.horizontal.3")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.brandPrimary)
                    Spacer()
                    Text(preferences.distanceUnit.formatDistance(meters: simulatedScanner.virtualDistanceMeters, locale: locale))
                        .font(AppTypography.monoMetric.weight(.bold))
                }

                Slider(value: $bindableSim.virtualDistanceMeters, in: 0.2...15.0, step: 0.1)

                Toggle(L10n.tr("Auto-Walk Closer & Farther", locale: locale), isOn: $bindableSim.isAutoWalkEnabled)
                    .font(AppTypography.caption)
            }
        }
    }

    private var feedbackControlsCard: some View {
        @Bindable var bindablePrefs = preferences

        return CardSurface(padding: 14, cornerRadius: 18) {
            VStack(spacing: 10) {
                Toggle(L10n.tr("Active Radar Ping Feedback", locale: locale), isOn: $isGeigerActive)
                    .font(AppTypography.cardTitle)
                Divider()
                Toggle(L10n.tr("Geiger Sonar Audio", locale: locale), isOn: $bindablePrefs.geigerAudioEnabled)
                    .font(AppTypography.caption)
                Toggle(L10n.tr("Haptic Pulse", locale: locale), isOn: $bindablePrefs.hapticsEnabled)
                    .font(AppTypography.caption)
                Toggle(L10n.tr("Keep Screen Awake", locale: locale), isOn: $bindablePrefs.keepScreenAwake)
                    .font(AppTypography.caption)
            }
        }
    }

    private var actionButtonsSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Task {
                        await dropLastSeenPin()
                    }
                } label: {
                    HStack {
                        if locationPinService.isCapturing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "mappin.and.ellipse")
                                .accessibilityHidden(true)
                        }
                        Text(L10n.tr("Drop Pin", locale: locale))
                    }
                    .font(AppTypography.cardTitle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                }
                .buttonStyle(.bordered)
                .disabled(locationPinService.isCapturing)

                Button {
                    saveOrSelectDevice()
                } label: {
                    Label(
                        savedRecord != nil ? L10n.tr("Saved", locale: locale) : L10n.tr("Save Device", locale: locale),
                        systemImage: savedRecord != nil ? "bookmark.fill" : "bookmark"
                    )
                    .font(AppTypography.cardTitle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                }
                .buttonStyle(.bordered)
                .tint(savedRecord != nil ? ThemeColors.zoneFound : ThemeColors.brandPrimary)
            }

            Button {
                markAsFound()
            } label: {
                Label(L10n.tr("I Found It!", locale: locale), systemImage: "checkmark.seal.fill")
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(ThemeColors.zoneFound, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func syncGeigerFeedback() {
        let shouldRun = isGeigerActive && liveDevice != nil && (preferences.geigerAudioEnabled || preferences.hapticsEnabled)
        if shouldRun {
            feedbackEngine.start(
                proximityScore: currentScore,
                audioEnabled: preferences.geigerAudioEnabled,
                hapticsEnabled: preferences.hapticsEnabled
            )
        } else {
            feedbackEngine.stop()
        }
    }

    private func persistLiveTelemetryIfSaved() {
        guard let saved = savedRecord, let live = liveDevice else { return }
        let now = Date()
        guard now.timeIntervalSince(lastPersistedTelemetryAt) >= 2.0 else { return }
        lastPersistedTelemetryAt = now
        saved.lastKnownRSSI = live.rawRSSI
        saved.lastKnownDistanceMeters = live.estimatedDistanceMeters
        saved.lastSeenAt = live.lastSeenAt
        saved.updatedAt = now
        hasUnsavedTelemetryChanges = true
    }

    private func syncWidget() {
        let nearbyCount = preferences.isDemoModeEnabled
            ? simulatedScanner.discoveredDevices.count
            : bleScanner.discoveredDevices.count
        SignalPingSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            nearbyCount: nearbyCount,
            modelContext: modelContext
        )
    }

    private func presentPaywallSafely() {
        HapticEngine.warning()
        if isPresentedInSheet {
            router.pendingPaywallAfterSheetDismiss = true
            dismiss()
        } else {
            router.showPaywall = true
        }
    }

    private func ensureSavedDeviceOrPromptPaywall() -> SavedBLEDevice? {
        if let existing = savedRecord {
            return existing
        }

        let currentCount = savedDevices.count
        guard storeManager.canSaveNewDevice(currentSavedCount: currentCount) else {
            presentPaywallSafely()
            return nil
        }

        let created = SavedBLEDevice(
            peripheralUUIDString: peripheralUUID.uuidString,
            name: displayName,
            category: displayCategory,
            manufacturerName: displayManufacturer,
            txPowerCalibration: txPowerCalibration,
            isFavorite: currentCount == 0,
            isSimulated: liveDevice?.isSimulated ?? isSimulatedHint,
            lastKnownRSSI: liveDevice?.rawRSSI,
            lastKnownDistanceMeters: liveDevice?.estimatedDistanceMeters,
            lastSeenAt: liveDevice?.lastSeenAt ?? Date(),
            sortOrder: currentCount
        )
        modelContext.insert(created)
        try? modelContext.save()
        if preferences.pinnedDeviceID == nil {
            preferences.pinnedDeviceID = created.id
        }
        syncWidget()
        return created
    }

    private func saveOrSelectDevice() {
        if savedRecord != nil {
            HapticEngine.impact(.light)
            statusBanner = L10n.tr("Already saved to your Devices tab.", locale: locale)
            return
        }
        if ensureSavedDeviceOrPromptPaywall() != nil {
            HapticEngine.success()
            statusBanner = L10n.tr("Device saved for quick tracking and map pins.", locale: locale)
        }
    }

    private func dropLastSeenPin() async {
        // Check free-device cap BEFORE requesting GPS permission or coordinates
        if savedRecord == nil && !storeManager.canSaveNewDevice(currentSavedCount: savedDevices.count) {
            presentPaywallSafely()
            return
        }

        HapticEngine.impact(.medium)
        guard let pin = await locationPinService.requestCurrentLocationPin() else {
            statusBanner = locationPinService.lastErrorMessage ?? L10n.tr("Could not capture location pin.", locale: locale)
            return
        }

        guard let targetDevice = ensureSavedDeviceOrPromptPaywall() else { return }

        targetDevice.lastPinLatitude = pin.latitude
        targetDevice.lastPinLongitude = pin.longitude
        targetDevice.lastPinLabel = pin.label
        targetDevice.lastPinUpdatedAt = pin.capturedAt
        targetDevice.lastKnownRSSI = liveDevice?.rawRSSI ?? targetDevice.lastKnownRSSI
        targetDevice.lastKnownDistanceMeters = liveDevice?.estimatedDistanceMeters ?? targetDevice.lastKnownDistanceMeters
        targetDevice.lastSeenAt = Date()
        targetDevice.updatedAt = Date()

        let record = SightingRecord(
            deviceID: targetDevice.id,
            peripheralUUIDString: targetDevice.peripheralUUIDString,
            deviceNameSnapshot: targetDevice.name,
            rssi: liveDevice?.rawRSSI ?? -65,
            estimatedDistanceMeters: liveDevice?.estimatedDistanceMeters ?? 1.5,
            latitude: pin.latitude,
            longitude: pin.longitude,
            locationLabel: pin.label,
            recordedAt: pin.capturedAt,
            isManualPin: true
        )
        modelContext.insert(record)
        try? modelContext.save()
        hasUnsavedTelemetryChanges = false
        syncWidget()

        HapticEngine.success()
        statusBanner = L10n.tr("Last-Seen Pin saved: %@", locale: locale, arguments: [pin.label])
    }

    private func markAsFound() {
        HapticEngine.success()
        feedbackEngine.stop()
        isGeigerActive = false
        if reduceMotion {
            showFoundCelebration = true
        } else {
            withAnimation {
                showFoundCelebration = true
            }
        }

        let record = SightingRecord(
            deviceID: savedRecord?.id,
            peripheralUUIDString: peripheralUUID.uuidString,
            deviceNameSnapshot: displayName,
            rssi: liveDevice?.rawRSSI ?? savedRecord?.lastKnownRSSI ?? -45,
            estimatedDistanceMeters: liveDevice?.estimatedDistanceMeters ?? 0.3,
            latitude: savedRecord?.lastPinLatitude,
            longitude: savedRecord?.lastPinLongitude,
            locationLabel: savedRecord?.lastPinLabel ?? "",
            recordedAt: Date(),
            isManualPin: false,
            isFoundEvent: true
        )
        modelContext.insert(record)

        if let saved = savedRecord {
            saved.lastKnownRSSI = liveDevice?.rawRSSI ?? saved.lastKnownRSSI
            saved.lastKnownDistanceMeters = liveDevice?.estimatedDistanceMeters ?? saved.lastKnownDistanceMeters
            saved.lastSeenAt = Date()
            saved.updatedAt = Date()
        }
        try? modelContext.save()
        hasUnsavedTelemetryChanges = false
        syncWidget()
    }
}
