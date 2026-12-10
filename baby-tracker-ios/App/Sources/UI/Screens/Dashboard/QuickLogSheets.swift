import SwiftData
import SwiftUI

public struct BottleLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let baby: BabyProfile

    @State private var amountML: Double
    @State private var content: BottleContentType = .breastMilk
    @State private var timestamp: Date = Date()
    @State private var notes: String = ""

    public init(baby: BabyProfile, defaultAmountML: Double = AppConstants.defaultBottleML) {
        self.baby = baby
        _amountML = State(initialValue: min(AppConstants.maxBottleML, max(AppConstants.minBottleML, defaultAmountML)))
    }

    private var unit: VolumeUnit {
        preferences.preferredVolumeUnit
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Amount", locale: locale)) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(unit.format(milliliters: amountML, locale: locale))
                                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.feedingAmber)
                            Spacer()
                            Text(unit == .oz
                                 ? VolumeUnit.ml.format(milliliters: amountML, locale: locale)
                                 : VolumeUnit.oz.format(milliliters: amountML, locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Slider(
                            value: $amountML,
                            in: AppConstants.minBottleML...360.0,
                            step: unit == .oz ? AppConstants.mlPerFluidOunce * 0.25 : 5.0
                        )
                        .tint(ThemeColors.feedingAmber)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(unit.quickPresets, id: \.self) { preset in
                                    let presetML = unit.toMilliliters(preset)
                                    let isSelected = abs(amountML - presetML) < 5.0
                                    Button {
                                        HapticEngine.selection()
                                        amountML = presetML
                                    } label: {
                                        Text(unit.format(milliliters: presetML, locale: locale))
                                            .font(AppTypography.captionBold)
                                            .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(
                                                isSelected ? ThemeColors.feedingAmber : ThemeColors.elevatedSurface,
                                                in: Capsule()
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L10n.tr("Bottle Contents", locale: locale)) {
                    Picker(L10n.tr("Bottle Contents", locale: locale), selection: $content) {
                        ForEach(BottleContentType.allCases) { item in
                            Text(item.localizedTitle(locale: locale)).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(L10n.tr("Time & Notes", locale: locale)) {
                    DatePicker(L10n.tr("Time", locale: locale), selection: $timestamp, in: ...Date())
                    TextField(L10n.tr("Notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.tr("Log Bottle", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) { save() }
                }
            }
        }
    }

    @MainActor
    private func save() {
        let log = FeedingLog(
            babyID: baby.id,
            timestamp: timestamp,
            endedAt: timestamp,
            feedingType: .bottle,
            bottleContent: content,
            amountML: amountML,
            notes: notes,
            baby: baby
        )
        modelContext.insert(log)
        baby.feedingLogs.append(log)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        dismiss()
    }
}

public struct SolidLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let baby: BabyProfile

    @State private var foodName: String = ""
    @State private var timestamp: Date = Date()
    @State private var notes: String = ""

    public init(baby: BabyProfile) {
        self.baby = baby
    }

    private var quickSuggestions: [String] {
        [
            L10n.tr("Oatmeal", locale: locale),
            L10n.tr("Avocado", locale: locale),
            L10n.tr("Banana", locale: locale),
            L10n.tr("Sweet Potato", locale: locale),
            L10n.tr("Pear Puree", locale: locale)
        ]
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Food", locale: locale)) {
                    TextField(L10n.tr("Food name (e.g. Avocado, Oatmeal)", locale: locale), text: $foodName)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quickSuggestions, id: \.self) { suggestion in
                                Button {
                                    HapticEngine.selection()
                                    foodName = suggestion
                                } label: {
                                    Text(suggestion)
                                        .font(AppTypography.captionBold)
                                        .foregroundStyle(foodName == suggestion ? .white : ThemeColors.textPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(
                                            foodName == suggestion ? ThemeColors.growthEmerald : ThemeColors.elevatedSurface,
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L10n.tr("Time & Notes", locale: locale)) {
                    DatePicker(L10n.tr("Time", locale: locale), selection: $timestamp, in: ...Date())
                    TextField(L10n.tr("Reaction or notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.tr("Log Solids", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) { save() }
                }
            }
        }
    }

    @MainActor
    private func save() {
        let cleaned = foodName.trimmingCharacters(in: .whitespacesAndNewlines)
        let log = FeedingLog(
            babyID: baby.id,
            timestamp: timestamp,
            endedAt: timestamp,
            feedingType: .solid,
            solidFoodName: cleaned.isEmpty ? L10n.tr("Solids", locale: locale) : cleaned,
            notes: notes,
            baby: baby
        )
        modelContext.insert(log)
        baby.feedingLogs.append(log)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        dismiss()
    }
}

public struct PumpingLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let baby: BabyProfile

    @State private var leftML: Double = 60
    @State private var rightML: Double = 60
    @State private var durationMinutes: Int = 15
    @State private var timestamp: Date = Date()
    @State private var notes: String = ""

    public init(baby: BabyProfile) {
        self.baby = baby
    }

    private var unit: VolumeUnit {
        preferences.preferredVolumeUnit
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Pumped Volume", locale: locale)) {
                    HStack {
                        Text(L10n.tr("Total Output", locale: locale))
                            .font(AppTypography.cardTitle)
                        Spacer()
                        Text(unit.format(milliliters: leftML + rightML, locale: locale))
                            .font(AppTypography.metricValue)
                            .foregroundStyle(ThemeColors.pumpingRose)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.tr("Left Side", locale: locale))
                            Spacer()
                            Text(unit.format(milliliters: leftML, locale: locale))
                                .monospacedDigit()
                        }
                        .font(AppTypography.captionBold)
                        Slider(value: $leftML, in: 0...250, step: unit == .oz ? AppConstants.mlPerFluidOunce * 0.25 : 5)
                            .tint(ThemeColors.pumpingRose)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.tr("Right Side", locale: locale))
                            Spacer()
                            Text(unit.format(milliliters: rightML, locale: locale))
                                .monospacedDigit()
                        }
                        .font(AppTypography.captionBold)
                        Slider(value: $rightML, in: 0...250, step: unit == .oz ? AppConstants.mlPerFluidOunce * 0.25 : 5)
                            .tint(ThemeColors.pumpingRose)
                    }

                    Stepper(
                        L10n.tr("Duration: %lld min", locale: locale, arguments: [durationMinutes]),
                        value: $durationMinutes,
                        in: 1...60
                    )
                }

                Section(L10n.tr("Time & Notes", locale: locale)) {
                    DatePicker(L10n.tr("Time", locale: locale), selection: $timestamp, in: ...Date())
                    TextField(L10n.tr("Notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.tr("Log Pumping", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) { save() }
                }
            }
        }
    }

    @MainActor
    private func save() {
        let log = PumpingLog(
            babyID: baby.id,
            timestamp: timestamp,
            durationSeconds: durationMinutes * 60,
            leftAmountML: leftML,
            rightAmountML: rightML,
            notes: notes,
            baby: baby
        )
        modelContext.insert(log)
        baby.pumpingLogs.append(log)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        dismiss()
    }
}

public struct ManualNursingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let baby: BabyProfile

    @State private var leftMinutes: Int = 8
    @State private var rightMinutes: Int = 8
    @State private var lastSide: BreastSide = .right
    @State private var timestamp: Date = Date()
    @State private var notes: String = ""

    public init(baby: BabyProfile) {
        self.baby = baby
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Nursing Duration", locale: locale)) {
                    Stepper(
                        L10n.tr("Left Breast: %lld min", locale: locale, arguments: [leftMinutes]),
                        value: $leftMinutes,
                        in: 0...90
                    )
                    Stepper(
                        L10n.tr("Right Breast: %lld min", locale: locale, arguments: [rightMinutes]),
                        value: $rightMinutes,
                        in: 0...90
                    )
                    Picker(L10n.tr("Last Side Fed", locale: locale), selection: $lastSide) {
                        ForEach(BreastSide.allCases) { side in
                            Text(side.localizedTitle(locale: locale)).tag(side)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(L10n.tr("Time & Notes", locale: locale)) {
                    DatePicker(L10n.tr("Start Time", locale: locale), selection: $timestamp, in: ...Date())
                    TextField(L10n.tr("Notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.tr("Log Nursing", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) { save() }
                        .disabled(leftMinutes == 0 && rightMinutes == 0)
                }
            }
        }
    }

    @MainActor
    private func save() {
        let totalSecs = (leftMinutes + rightMinutes) * 60
        let log = FeedingLog(
            babyID: baby.id,
            timestamp: timestamp,
            endedAt: timestamp.addingTimeInterval(TimeInterval(totalSecs)),
            feedingType: .nursing,
            leftDurationSeconds: leftMinutes * 60,
            rightDurationSeconds: rightMinutes * 60,
            lastSide: lastSide,
            notes: notes,
            baby: baby
        )
        modelContext.insert(log)
        baby.feedingLogs.append(log)
        timerEngine.setRecommendedNextSide(lastSide.opposite, for: baby.id)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        dismiss()
    }
}

public struct ManualSleepSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let baby: BabyProfile

    @State private var sleepType: SleepType = .nap
    @State private var startedAt: Date = Date().addingTimeInterval(-3600)
    @State private var endedAt: Date = Date()
    @State private var notes: String = ""

    public init(baby: BabyProfile) {
        self.baby = baby
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Sleep Details", locale: locale)) {
                    Picker(L10n.tr("Sleep Type", locale: locale), selection: $sleepType) {
                        ForEach(SleepType.allCases) { item in
                            Text(item.localizedTitle(locale: locale)).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    DatePicker(L10n.tr("Fell Asleep", locale: locale), selection: $startedAt, in: ...endedAt)
                    let minEnd = min(startedAt, Date())
                    DatePicker(L10n.tr("Woke Up", locale: locale), selection: $endedAt, in: minEnd...max(minEnd, Date()))
                        .onChange(of: startedAt) { _, newStart in
                            if endedAt < newStart {
                                endedAt = newStart
                            }
                        }
                        .onChange(of: endedAt) { _, newEnd in
                            if startedAt > newEnd {
                                startedAt = newEnd
                            }
                        }

                    let mins = max(1, Int(endedAt.timeIntervalSince(startedAt) / 60.0))
                    HStack {
                        Text(L10n.tr("Duration", locale: locale))
                        Spacer()
                        Text(BabyDurationFormatting.compactMinutesFromMinutes(mins, locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.sleepIndigo)
                    }
                }

                Section(L10n.tr("Notes", locale: locale)) {
                    TextField(L10n.tr("Notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.tr("Log Sleep", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) { save() }
                }
            }
        }
    }

    @MainActor
    private func save() {
        let secs = max(60, Int(endedAt.timeIntervalSince(startedAt)))
        let session = SleepSession(
            babyID: baby.id,
            startedAt: startedAt,
            endedAt: endedAt,
            sleepType: sleepType,
            durationSeconds: secs,
            notes: notes,
            baby: baby
        )
        modelContext.insert(session)
        baby.sleepSessions.append(session)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        dismiss()
    }
}

public struct GrowthMeasurementSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let baby: BabyProfile

    @State private var measuredAt: Date = Date()
    @State private var includeWeight: Bool = true
    @State private var weightKg: Double = 6.0
    @State private var includeLength: Bool = true
    @State private var lengthCm: Double = 60.0
    @State private var includeHead: Bool = false
    @State private var headCm: Double = 40.0
    @State private var notes: String = ""

    public init(baby: BabyProfile) {
        self.baby = baby
        let latest = baby.growthMeasurements.sorted { $0.measuredAt > $1.measuredAt }.first
        _weightKg = State(initialValue: latest?.weightKg ?? 5.8)
        _lengthCm = State(initialValue: latest?.lengthCm ?? 59.5)
        _headCm = State(initialValue: latest?.headCircumferenceCm ?? 39.5)
    }

    private var unitSystem: GrowthUnitSystem {
        preferences.preferredGrowthUnitSystem
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Date", locale: locale)) {
                    let maxMeasureDate = max(baby.birthDate, Date())
                    let minMeasureDate = min(baby.birthDate, maxMeasureDate)
                    DatePicker(L10n.tr("Measured On", locale: locale), selection: $measuredAt, in: minMeasureDate...maxMeasureDate, displayedComponents: .date)
                }

                let ageMonths = baby.ageInMonthsWHO(at: measuredAt)

                Section {
                    Toggle(isOn: $includeWeight) {
                        HStack {
                            Text(L10n.tr("Weight", locale: locale))
                            Spacer()
                            if includeWeight {
                                let p = WHOGrowthCalculator.percentile(value: weightKg, metric: .weightKg, sex: baby.sex, ageMonths: ageMonths)
                                Text("\(unitSystem.formatWeight(kg: weightKg, locale: locale)) (P\(Int(p.rounded())))")
                                    .font(AppTypography.captionBold)
                                    .foregroundStyle(ThemeColors.growthEmerald)
                            }
                        }
                    }
                    if includeWeight {
                        Slider(value: $weightKg, in: 1.5...20.0, step: 0.05)
                            .tint(ThemeColors.growthEmerald)
                    }

                    Toggle(isOn: $includeLength) {
                        HStack {
                            Text(L10n.tr("Length", locale: locale))
                            Spacer()
                            if includeLength {
                                let p = WHOGrowthCalculator.percentile(value: lengthCm, metric: .lengthCm, sex: baby.sex, ageMonths: ageMonths)
                                Text("\(unitSystem.formatLength(cm: lengthCm, locale: locale)) (P\(Int(p.rounded())))")
                                    .font(AppTypography.captionBold)
                                    .foregroundStyle(ThemeColors.diaperSky)
                            }
                        }
                    }
                    if includeLength {
                        Slider(value: $lengthCm, in: 35.0...105.0, step: 0.5)
                            .tint(ThemeColors.diaperSky)
                    }

                    Toggle(isOn: $includeHead) {
                        HStack {
                            Text(L10n.tr("Head Circumference", locale: locale))
                            Spacer()
                            if includeHead {
                                let p = WHOGrowthCalculator.percentile(value: headCm, metric: .headCircumferenceCm, sex: baby.sex, ageMonths: ageMonths)
                                Text("\(unitSystem.formatLength(cm: headCm, locale: locale)) (P\(Int(p.rounded())))")
                                    .font(AppTypography.captionBold)
                                    .foregroundStyle(ThemeColors.sleepIndigo)
                            }
                        }
                    }
                    if includeHead {
                        Slider(value: $headCm, in: 25.0...55.0, step: 0.2)
                            .tint(ThemeColors.sleepIndigo)
                    }
                } header: {
                    Text(L10n.tr("Measurements", locale: locale))
                } footer: {
                    Text(L10n.tr("WHO percentiles are shown for informational tracking only and do not replace professional pediatric evaluation.", locale: locale))
                }

                Section(L10n.tr("Notes", locale: locale)) {
                    TextField(L10n.tr("Clinic visit or notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(L10n.tr("Log Growth", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) { save() }
                        .disabled(!includeWeight && !includeLength && !includeHead)
                }
            }
        }
    }

    @MainActor
    private func save() {
        let measurement = GrowthMeasurement(
            babyID: baby.id,
            measuredAt: measuredAt,
            weightKg: includeWeight ? weightKg : nil,
            lengthCm: includeLength ? lengthCm : nil,
            headCircumferenceCm: includeHead ? headCm : nil,
            notes: notes,
            baby: baby
        )
        modelContext.insert(measurement)
        baby.growthMeasurements.append(measurement)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        dismiss()
    }
}
