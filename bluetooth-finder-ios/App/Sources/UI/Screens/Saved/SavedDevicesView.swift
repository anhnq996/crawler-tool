import SwiftData
import SwiftUI

public struct SavedDevicesView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner
    @Environment(BLEStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\SavedBLEDevice.sortOrder), SortDescriptor(\SavedBLEDevice.createdAt)])
    private var savedDevices: [SavedBLEDevice]

    @Query(sort: [SortDescriptor(\SightingRecord.recordedAt, order: .reverse)])
    private var sightings: [SightingRecord]

    @State private var editingDevice: SavedBLEDevice? = nil
    @State private var bannerMessage: String? = nil

    public init() {}

    private var nearbyLookup: [UUID: DiscoveredBLEDevice] {
        let source = preferences.isDemoModeEnabled
            ? simulatedScanner.discoveredDevices
            : bleScanner.discoveredDevices
        var map: [UUID: DiscoveredBLEDevice] = [:]
        for item in source {
            map[item.peripheralUUID] = item
        }
        return map
    }

    public var body: some View {
        NavigationStack {
            List {
                if let bannerMessage {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ThemeColors.zoneFound)
                                .accessibilityHidden(true)
                            Text(bannerMessage)
                                .font(AppTypography.caption)
                        }
                    }
                }

                Section {
                    LastSeenMapView(devices: savedDevices)
                        .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                        .listRowBackground(Color.clear)
                } header: {
                    HStack {
                        Text(L10n.tr("Last-Seen Map Pins", locale: locale))
                        Spacer()
                        Text(L10n.tr("Optional GPS", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                }

                Section {
                    if savedDevices.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.tr("No Saved Devices Yet", locale: locale))
                                .font(AppTypography.cardTitle)
                            Text(L10n.tr("Save up to %d devices free forever from the Radar tab, or load demo saved devices to preview map pins.", locale: locale, arguments: [AppConstants.freeDeviceLimit]))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)

                            HStack(spacing: 10) {
                                Button(L10n.tr("Open Radar", locale: locale)) {
                                    HapticEngine.impact(.light)
                                    router.selectedTab = .radar
                                }
                                .buttonStyle(.borderedProminent)

                                Button(L10n.tr("Load Demo Devices", locale: locale)) {
                                    HapticEngine.impact(.light)
                                    DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                                    preferences.isDemoModeEnabled = true
                                    simulatedScanner.start()
                                    syncWidgetAndRegistry()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(savedDevices) { device in
                            savedDeviceRow(device)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteDevice(device)
                                    } label: {
                                        Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                    }

                                    Button {
                                        editingDevice = device
                                    } label: {
                                        Label(L10n.tr("Edit", locale: locale), systemImage: "pencil")
                                    }
                                    .tint(.orange)
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                    Button {
                                        pinDeviceForWidget(device)
                                    } label: {
                                        Label(L10n.tr("Pin", locale: locale), systemImage: "pin.fill")
                                    }
                                    .tint(ThemeColors.brandPrimary)
                                }
                        }
                    }
                } header: {
                    HStack {
                        Text(L10n.tr("Saved Devices", locale: locale))
                        Spacer()
                        if storeManager.isPro {
                            Text(L10n.tr("Pro Unlimited", locale: locale))
                                .font(AppTypography.badge)
                                .foregroundStyle(ThemeColors.zoneFound)
                        } else {
                            Button {
                                HapticEngine.impact(.light)
                                router.showPaywall = true
                            } label: {
                                Text(L10n.tr("%d/%d Free", locale: locale, arguments: [min(savedDevices.count, AppConstants.freeDeviceLimit), AppConstants.freeDeviceLimit]))
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.brandPrimary)
                            }
                        }
                    }
                }

                if !sightings.isEmpty {
                    Section {
                        let visibleSightings = storeManager.canViewFullPinHistory()
                            ? Array(sightings.prefix(15))
                            : Array(sightings.prefix(3))
                        ForEach(visibleSightings) { sighting in
                            sightingRow(sighting)
                        }

                        if !storeManager.canViewFullPinHistory() && sightings.count > 3 {
                            Button {
                                HapticEngine.impact(.light)
                                router.showPaywall = true
                            } label: {
                                Label(L10n.tr("Unlock Full Sighting & Pin History (%d total)", locale: locale, arguments: [sightings.count]), systemImage: "sparkles")
                                    .font(AppTypography.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.brandPrimary)
                            }
                        }
                    } header: {
                        Text(L10n.tr("Recent Sightings & Pins", locale: locale))
                    }
                }
            }
            .navigationTitle(L10n.tr("Saved Devices", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editingDevice) { device in
                EditSavedDeviceSheet(device: device)
            }
        }
    }

    private func savedDeviceRow(_ device: SavedBLEDevice) -> some View {
        let targetUUID = device.peripheralUUID ?? device.id
        let live = device.peripheralUUID.flatMap { nearbyLookup[$0] }
        let isPinned = preferences.pinnedDeviceID == device.id || (preferences.pinnedDeviceID == nil && device.isFavorite)

        return NavigationLink {
            DeviceFinderView(
                peripheralUUID: targetUUID,
                fallbackName: device.name,
                fallbackCategory: device.category,
                fallbackManufacturer: device.manufacturerName,
                txPowerCalibration: device.txPowerCalibration,
                isSimulatedHint: device.isSimulated,
                isPresentedInSheet: false
            )
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.fromHex(device.category.accentColorHex).opacity(0.16))
                        .frame(width: 42, height: 42)
                    Image(systemName: device.category.sfSymbol)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(ThemeColors.fromHex(device.category.accentColorHex))
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(device.name)
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .accessibilityLabel(L10n.tr("Pin", locale: locale))
                        }
                    }

                    if let live {
                        Text(L10n.tr("Nearby · %@ · %d dBm", locale: locale, arguments: [preferences.distanceUnit.formatDistance(meters: live.estimatedDistanceMeters, locale: locale), live.rawRSSI]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.zoneFound)
                    } else if !device.lastPinLabel.isEmpty {
                        Text(device.lastPinLabel)
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else if let dist = device.lastKnownDistanceMeters {
                        Text(L10n.tr("Last known: %@", locale: locale, arguments: [preferences.distanceUnit.formatDistance(meters: dist, locale: locale)]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        Text(device.category.localizedTitle(locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Spacer()

                if let live {
                    ProximityZoneBadge(zone: live.proximityZone)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private func sightingRow(_ sighting: SightingRecord) -> some View {
        HStack(spacing: 10) {
            Image(systemName: sighting.isFoundEvent ? "checkmark.seal.fill" : (sighting.isManualPin ? "mappin.circle.fill" : "dot.radiowaves.left.and.right"))
                .foregroundStyle(sighting.isFoundEvent ? ThemeColors.zoneFound : ThemeColors.brandPrimary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(sighting.deviceNameSnapshot.isEmpty ? L10n.tr("BLE Device", locale: locale) : sighting.deviceNameSnapshot)
                    .font(AppTypography.cardTitle)
                Text(sighting.locationLabel.isEmpty
                     ? preferences.distanceUnit.formatDistance(meters: sighting.estimatedDistanceMeters, locale: locale)
                     : sighting.locationLabel)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
            Spacer()
            Text(sighting.recordedAt, style: .relative)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func pinDeviceForWidget(_ device: SavedBLEDevice) {
        HapticEngine.impact(.light)
        preferences.pinnedDeviceID = device.id
        device.isFavorite = true
        device.updatedAt = Date()
        try? modelContext.save()
        syncWidgetAndRegistry()
        bannerMessage = L10n.tr("%@ pinned to Home & Lock Screen Widgets.", locale: locale, arguments: [device.name])
    }

    private func deleteDevice(_ device: SavedBLEDevice) {
        HapticEngine.impact(.medium)
        let targetID = device.id
        let matchingSightings = sightings.filter { $0.deviceID == targetID }
        for sighting in matchingSightings {
            modelContext.delete(sighting)
        }
        modelContext.delete(device)
        try? modelContext.save()

        if preferences.pinnedDeviceID == targetID {
            preferences.pinnedDeviceID = nil
        }
        syncWidgetAndRegistry()
    }

    private func syncWidgetAndRegistry() {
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
}
