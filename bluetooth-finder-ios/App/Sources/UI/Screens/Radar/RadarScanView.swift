import CoreBluetooth
import SwiftData
import SwiftUI

public struct RadarScanView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner
    @Environment(BLEStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\SavedBLEDevice.sortOrder), SortDescriptor(\SavedBLEDevice.createdAt)])
    private var savedDevices: [SavedBLEDevice]

    @State private var selectedCategory: BLEDeviceCategory? = nil
    @State private var searchText: String = ""

    public init() {}

    private var isDemoActive: Bool {
        preferences.isDemoModeEnabled
    }

    private var isActivelyScanning: Bool {
        isDemoActive ? simulatedScanner.isRunning : bleScanner.isScanning
    }

    private var activeSourceDevices: [DiscoveredBLEDevice] {
        isDemoActive ? simulatedScanner.discoveredDevices : bleScanner.discoveredDevices
    }

    private var filteredDevices: [DiscoveredBLEDevice] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return activeSourceDevices.filter { device in
            if let selectedCategory, device.category != selectedCategory {
                return false
            }
            if query.isEmpty {
                return true
            }
            return device.name.lowercased().contains(query)
                || device.manufacturerName.lowercased().contains(query)
                || device.category.localizedTitle(locale: locale).lowercased().contains(query)
        }
    }

    private var savedUUIDSet: Set<UUID> {
        Set(savedDevices.compactMap(\.peripheralUUID))
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        radarHeroCard
                        if isDemoActive {
                            demoBanner
                        } else if let error = bleScanner.lastErrorMessage {
                            bluetoothNoticeCard(message: error)
                        }
                        categoryFilterStrip
                        deviceListSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle(L10n.tr("SignalPing Radar", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: L10n.tr("Search AirPods, Pencil, brand…", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !storeManager.isPro {
                        Button {
                            HapticEngine.impact(.light)
                            router.showPaywall = true
                        } label: {
                            Label(L10n.tr("Pro", locale: locale), systemImage: "sparkles")
                                .font(AppTypography.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ThemeColors.brandPrimary.opacity(0.16), in: Capsule())
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        toggleScan()
                    } label: {
                        Label(
                            isActivelyScanning ? L10n.tr("Pause", locale: locale) : L10n.tr("Scan", locale: locale),
                            systemImage: isActivelyScanning ? "pause.circle.fill" : "play.circle.fill"
                        )
                    }
                }
            }
            .onChange(of: activeSourceDevices.count) { _, newCount in
                SignalPingSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    nearbyCount: newCount,
                    modelContext: modelContext
                )
            }
        }
    }

    private var radarHeroCard: some View {
        CardSurface(padding: 16, cornerRadius: 22) {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(isActivelyScanning ? ThemeColors.zoneFound : ThemeColors.zoneWarm)
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            Text(statusTitle)
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        Text(L10n.tr("%d nearby BLE signal(s) detected", locale: locale, arguments: [filteredDevices.count]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    Spacer()

                    Button {
                        toggleScan()
                    } label: {
                        Text(isActivelyScanning ? L10n.tr("Stop", locale: locale) : L10n.tr("Scan", locale: locale))
                            .font(AppTypography.cardTitle)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                }

                RadarSweepCanvas(devices: filteredDevices, isScanning: isActivelyScanning)
                    .frame(height: 175)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .background(
                        ThemeColors.elevatedSurface.opacity(0.6),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
        }
    }

    private var statusTitle: String {
        if isDemoActive {
            return simulatedScanner.isRunning ? L10n.tr("Demo Radar Active", locale: locale) : L10n.tr("Demo Radar Paused", locale: locale)
        }
        if bleScanner.isScanning {
            return L10n.tr("Scanning Nearby BLE…", locale: locale)
        }
        return L10n.tr("Scanner Paused", locale: locale)
    }

    private var demoBanner: some View {
        CardSurface(padding: 12, cornerRadius: 16, borderColor: ThemeColors.brandPrimary.opacity(0.35)) {
            HStack(spacing: 10) {
                Image(systemName: "waveform.and.magnifyingglass")
                    .font(.title3)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Interactive Demo Radar", locale: locale))
                        .font(AppTypography.cardTitle)
                    Text(L10n.tr("Simulating nearby AirPods, Pencil, Fitbit, Sony & Tag signals. Tap any item to test the live finder.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer()
                Button(L10n.tr("Live BLE", locale: locale)) {
                    HapticEngine.impact(.light)
                    preferences.isDemoModeEnabled = false
                    bleScanner.startScanning()
                }
                .font(AppTypography.caption.weight(.semibold))
                .buttonStyle(.bordered)
            }
        }
    }

    private func bluetoothNoticeCard(message: String) -> some View {
        CardSurface(padding: 12, cornerRadius: 16, borderColor: ThemeColors.zoneWarm.opacity(0.45)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(ThemeColors.zoneWarm)
                        .accessibilityHidden(true)
                    Text(message)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                HStack(spacing: 10) {
                    Button(L10n.tr("Try Demo Radar", locale: locale)) {
                        HapticEngine.impact(.light)
                        preferences.isDemoModeEnabled = true
                        simulatedScanner.start()
                    }
                    .buttonStyle(.borderedProminent)

                    if bleScanner.bluetoothState == .unauthorized {
                        Button(L10n.tr("Open Settings", locale: locale)) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private var categoryFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: L10n.tr("All", locale: locale), symbol: "square.grid.2x2", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(BLEDeviceCategory.allCases) { category in
                    filterChip(
                        title: category.shortLabel(locale: locale),
                        symbol: category.sfSymbol,
                        isSelected: selectedCategory == category
                    ) {
                        selectedCategory = (selectedCategory == category) ? nil : category
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterChip(title: String, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.impact(.light)
            action()
        } label: {
            Label(title, systemImage: symbol)
                .font(AppTypography.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                .background(
                    isSelected ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? ThemeColors.brandPrimary : ThemeColors.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var deviceListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("Nearby Devices", locale: locale))
                    .font(AppTypography.sectionHeader)
                Spacer()
                Text(L10n.tr("Free · Zero Ads", locale: locale))
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.zoneFound)
            }

            if filteredDevices.isEmpty {
                CardSurface {
                    VStack(spacing: 10) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.largeTitle)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .accessibilityHidden(true)
                        Text(L10n.tr("No Matching Devices Nearby", locale: locale))
                            .font(AppTypography.sectionHeader)
                        Text(L10n.tr("Start scanning near your lost device, clear category filters, or try Demo Radar to test SignalPing offline.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .multilineTextAlignment(.center)
                        if !isDemoActive {
                            Button(L10n.tr("Try Demo Radar", locale: locale)) {
                                HapticEngine.impact(.light)
                                preferences.isDemoModeEnabled = true
                                simulatedScanner.start()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(filteredDevices) { device in
                        NavigationLink {
                            DeviceFinderView(
                                peripheralUUID: device.peripheralUUID,
                                fallbackName: device.name,
                                fallbackCategory: device.category,
                                fallbackManufacturer: device.manufacturerName,
                                txPowerCalibration: device.advertisement.txPowerLevel ?? device.category.defaultTxPower,
                                isSimulatedHint: device.isSimulated,
                                isPresentedInSheet: false
                            )
                        } label: {
                            deviceRowCard(device)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func deviceRowCard(_ device: DiscoveredBLEDevice) -> some View {
        let zoneColor = ThemeColors.color(for: device.proximityZone)
        let isSaved = savedUUIDSet.contains(device.peripheralUUID)

        return CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(zoneColor.opacity(0.16))
                        .frame(width: 44, height: 44)
                    Image(systemName: device.category.sfSymbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(zoneColor)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(device.name)
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)

                        if isSaved {
                            Image(systemName: "bookmark.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .accessibilityLabel(L10n.tr("Saved", locale: locale))
                        }
                        if device.isFlaggedUnknownTracker {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.alertRed)
                                .accessibilityLabel(L10n.tr("Offline Unknown Tracker Watch", locale: locale))
                        }
                    }

                    HStack(spacing: 6) {
                        Text(device.manufacturerName.isEmpty ? device.category.shortLabel(locale: locale) : device.manufacturerName)
                        Text("·")
                        Text(preferences.distanceUnit.formatDistance(meters: device.estimatedDistanceMeters, locale: locale))
                        Text("·")
                        Text(L10n.tr("%d dBm", locale: locale, arguments: [device.rawRSSI]))
                            .font(AppTypography.monoMetric)
                    }
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 6) {
                    SignalBarsView(activeBars: device.signalBarCount, tint: zoneColor)
                    ProximityZoneBadge(zone: device.proximityZone)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func toggleScan() {
        HapticEngine.impact(.light)
        if isDemoActive {
            if simulatedScanner.isRunning {
                simulatedScanner.stop()
            } else {
                simulatedScanner.start()
            }
        } else {
            if bleScanner.isScanning {
                bleScanner.stopScanning()
            } else {
                bleScanner.startScanning()
            }
        }
    }
}
