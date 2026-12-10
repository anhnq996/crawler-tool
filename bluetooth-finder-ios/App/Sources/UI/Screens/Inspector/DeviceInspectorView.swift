import SwiftUI

public struct DeviceInspectorView: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner

    @State private var expandedUUIDs: Set<UUID> = []
    @State private var bannerMessage: String? = nil

    public init() {}

    private var activeDevices: [DiscoveredBLEDevice] {
        preferences.isDemoModeEnabled
            ? simulatedScanner.discoveredDevices
            : bleScanner.discoveredDevices
    }

    private var flaggedTrackers: [DiscoveredBLEDevice] {
        activeDevices.filter(\.isFlaggedUnknownTracker)
    }

    public var body: some View {
        NavigationStack {
            List {
                if let bannerMessage {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundStyle(ThemeColors.zoneFound)
                            Text(bannerMessage)
                                .font(AppTypography.caption)
                        }
                    }
                }

                // Unknown Tracker Watch Section
                Section {
                    if flaggedTrackers.isEmpty {
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.zoneFound)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr("No Unknown Trackers Flagged"))
                                    .font(AppTypography.cardTitle)
                                Text(L10n.tr("Monitors unsaved FindMy, Tile, and SmartTag beacons seen persistently nearby without requiring cloud accounts."))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        ForEach(flaggedTrackers) { tracker in
                            trackerAlertRow(tracker)
                        }
                    }
                } header: {
                    HStack {
                        Text(L10n.tr("Offline Unknown Tracker Watch"))
                        Spacer()
                        Text(L10n.tr("On-Device"))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                }

                // Raw BLE Advertisement Inspector
                Section {
                    if activeDevices.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.tr("No Live BLE Packets Yet"))
                                .font(AppTypography.cardTitle)
                            Text(L10n.tr("Start live scanning on the Radar tab or enable Demo Radar to inspect raw manufacturer bytes, Apple Continuity subtypes, and GATT service UUIDs."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(activeDevices) { device in
                            inspectorDeviceRow(device)
                        }
                    }
                } header: {
                    Text(L10n.tr("BLE Advertisement Packets (%d)", activeDevices.count))
                } footer: {
                    Text(L10n.tr("iOS CoreBluetooth assigns rotating local UUIDs to protect privacy rather than exposing raw hardware MAC addresses."))
                }
            }
            .navigationTitle(L10n.tr("BLE Inspector"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func trackerAlertRow(_ tracker: DiscoveredBLEDevice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.title2)
                    .foregroundStyle(ThemeColors.alertRed)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tracker.name)
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.alertRed)
                    Text(tracker.trackerAlertReason ?? L10n.tr("Persistent unknown tracker beacon detected nearby."))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }

            HStack(spacing: 10) {
                Button {
                    router.presentedFinderTarget = FinderSheetTarget(
                        peripheralUUID: tracker.peripheralUUID,
                        fallbackName: tracker.name,
                        fallbackCategory: tracker.category,
                        fallbackManufacturer: tracker.manufacturerName,
                        isSimulated: tracker.isSimulated
                    )
                } label: {
                    Label(L10n.tr("Locate Signal"), systemImage: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(.borderedProminent)
                .tint(ThemeColors.alertRed)

                Button {
                    whitelistTracker(tracker)
                } label: {
                    Text(L10n.tr("Mark as Mine"))
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 6)
    }

    private func inspectorDeviceRow(_ device: DiscoveredBLEDevice) -> some View {
        let isExpanded = expandedUUIDs.contains(device.peripheralUUID)

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isExpanded {
                        expandedUUIDs.remove(device.peripheralUUID)
                    } else {
                        expandedUUIDs.insert(device.peripheralUUID)
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: device.category.sfSymbol)
                        .foregroundStyle(ThemeColors.fromHex(device.category.accentColorHex))
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(device.name)
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text("\(device.advertisement.formattedCompanyID) · \(device.manufacturerName.isEmpty ? L10n.tr("Unknown Vendor") : device.manufacturerName)")
                            .font(AppTypography.monoMetric)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    Spacer()

                    Text(L10n.tr("%d dBm", device.rawRSSI))
                        .font(AppTypography.monoMetric.weight(.semibold))
                        .foregroundStyle(ThemeColors.color(for: device.proximityZone))

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    metadataRow(label: L10n.tr("Peripheral UUID"), value: device.peripheralUUID.uuidString)
                    if let subtype = device.advertisement.appleContinuitySubtype {
                        metadataRow(label: L10n.tr("Continuity Type"), value: subtype)
                    }
                    metadataRow(
                        label: L10n.tr("Service UUIDs"),
                        value: device.advertisement.serviceUUIDs.isEmpty ? "—" : device.advertisement.serviceUUIDs.joined(separator: ", ")
                    )
                    metadataRow(
                        label: L10n.tr("Manufacturer Hex"),
                        value: device.advertisement.manufacturerDataHex.isEmpty ? "—" : device.advertisement.manufacturerDataHex
                    )
                    metadataRow(
                        label: L10n.tr("TX Power"),
                        value: device.advertisement.txPowerLevel.map { L10n.tr("%d dBm", $0) } ?? L10n.tr("Default (%d dBm)", AppConstants.defaultTxPowerDBM)
                    )
                    metadataRow(
                        label: L10n.tr("Connectable"),
                        value: device.advertisement.isConnectable ? L10n.tr("Yes") : L10n.tr("No (Beacon)")
                    )
                }
                .padding(10)
                .background(ThemeColors.elevatedSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(.vertical, 4)
    }

    private func metadataRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(AppTypography.badge)
                .foregroundStyle(ThemeColors.textSecondary)
            Text(value)
                .font(AppTypography.monoMetric)
                .foregroundStyle(ThemeColors.textPrimary)
                .textSelection(.enabled)
        }
    }

    private func whitelistTracker(_ tracker: DiscoveredBLEDevice) {
        HapticEngine.success()
        if tracker.isSimulated {
            simulatedScanner.whitelistUnknownTracker(tracker.peripheralUUID)
        } else {
            bleScanner.whitelistUnknownTracker(tracker.peripheralUUID)
        }
        bannerMessage = L10n.tr("Dismissed alert for %@ for this scan session.", tracker.name)
    }
}
