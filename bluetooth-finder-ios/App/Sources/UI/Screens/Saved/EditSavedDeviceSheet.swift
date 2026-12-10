import SwiftData
import SwiftUI

public struct EditSavedDeviceSheet: View {
    private enum Field: Hashable {
        case name
        case notes
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(BLEStoreManager.self) private var storeManager
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner

    public let device: SavedBLEDevice

    @State private var name: String
    @State private var category: BLEDeviceCategory
    @State private var txPowerCalibration: Double
    @State private var notes: String
    @State private var isFavorite: Bool
    @FocusState private var focusedField: Field?

    public init(device: SavedBLEDevice) {
        self.device = device
        _name = State(initialValue: device.name)
        _category = State(initialValue: device.category)
        _txPowerCalibration = State(initialValue: Double(device.txPowerCalibration))
        _notes = State(initialValue: device.notes)
        _isFavorite = State(initialValue: device.isFavorite)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Device Details", locale: locale)) {
                    TextField(L10n.tr("Device Name", locale: locale), text: $name)
                        .focused($focusedField, equals: .name)

                    Picker(L10n.tr("Category", locale: locale), selection: $category) {
                        ForEach(BLEDeviceCategory.allCases) { item in
                            Label(item.localizedTitle(locale: locale), systemImage: item.sfSymbol).tag(item)
                        }
                    }

                    Toggle(L10n.tr("Pin as Favorite / Widget Target", locale: locale), isOn: $isFavorite)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(L10n.tr("1m TX Power Calibration", locale: locale))
                            Spacer()
                            Text(L10n.tr("%d dBm", locale: locale, arguments: [Int(txPowerCalibration.rounded())]))
                                .font(AppTypography.monoMetric.weight(.semibold))
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        Slider(value: $txPowerCalibration, in: -75...(-45), step: 1)
                        Text(L10n.tr("Adjusts distance estimation if this device broadcasts stronger or weaker than -59 dBm at 1 meter.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                } header: {
                    Text(L10n.tr("Signal Calibration", locale: locale))
                }

                Section(L10n.tr("Notes", locale: locale)) {
                    TextField(L10n.tr("Where you usually keep this item…", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focusedField, equals: .notes)
                }
            }
            .navigationTitle(L10n.tr("Edit Saved Device", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveChanges()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                }
            }
        }
    }

    private func saveChanges() {
        device.name = SavedBLEDevice.sanitizeName(name, fallbackCategory: category)
        device.category = category
        device.txPowerCalibration = SavedBLEDevice.clampTxPower(Int(txPowerCalibration.rounded()))
        device.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        device.isFavorite = isFavorite
        device.updatedAt = Date()

        if isFavorite {
            preferences.pinnedDeviceID = device.id
        }

        try? modelContext.save()

        let nearbyCount = preferences.isDemoModeEnabled
            ? simulatedScanner.discoveredDevices.count
            : bleScanner.discoveredDevices.count
        SignalPingSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            nearbyCount: nearbyCount,
            modelContext: modelContext
        )
        HapticEngine.success()
        dismiss()
    }
}
