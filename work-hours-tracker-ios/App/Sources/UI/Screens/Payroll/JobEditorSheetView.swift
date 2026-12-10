import CoreLocation
import MapKit
import SwiftData
import SwiftUI
import UIKit

public struct JobEditorSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(GeofenceReminderService.self) private var geofenceService

    public let existingJob: JobProfile?

    @State private var name: String = ""
    @State private var employerName: String = ""
    @State private var colorHex: String = JobColorPalette.ledgerTeal.rawValue
    @State private var currencyCode: String = "USD"
    @State private var hourlyRate: Double = AppConstants.defaultHourlyRate
    @State private var dailyExpenseStipend: Double = 0.0

    @State private var payPeriodFrequency: PayPeriodFrequency = .biWeekly
    @State private var payPeriodStartWeekday: PeriodStartWeekday = .monday
    @State private var payPeriodAnchorDate: Date = Date()

    @State private var overtimeMode: OvertimeRuleMode = .dailyAndWeekly
    @State private var dailyOTThreshold: Double = AppConstants.defaultDailyOTThresholdHours
    @State private var doubleTimeThreshold: Double = AppConstants.defaultDoubleTimeThresholdHours
    @State private var weeklyOTThreshold: Double = AppConstants.defaultWeeklyOTThresholdHours
    @State private var otMultiplier: Double = AppConstants.defaultOTMultiplier
    @State private var dtMultiplier: Double = AppConstants.defaultDoubleTimeMultiplier

    @State private var autoBreakEnabled: Bool = false
    @State private var autoBreakTriggerHours: Double = AppConstants.defaultAutoBreakTriggerHours
    @State private var autoBreakMinutes: Int = AppConstants.defaultAutoBreakMinutes

    @State private var taxPreset: TaxFilingPreset = .standardW2
    @State private var federalTaxPercent: Double = AppConstants.defaultFederalTaxPercent
    @State private var stateTaxPercent: Double = AppConstants.defaultStateTaxPercent
    @State private var payrollTaxPercent: Double = AppConstants.defaultPayrollTaxPercent

    @State private var geofenceEnabled: Bool = false
    @State private var geofenceLocationName: String = ""
    @State private var geofenceLatitude: Double? = nil
    @State private var geofenceLongitude: Double? = nil
    @State private var geofenceRadiusMeters: Double = AppConstants.defaultGeofenceRadiusMeters
    @State private var addressSearchQuery: String = ""
    @State private var isGeocoding: Bool = false
    @State private var geofenceStatusMessage: String? = nil
    @State private var mapCameraPosition: MapCameraPosition = .automatic

    @State private var didInitialize = false

    public init(existingJob: JobProfile? = nil) {
        self.existingJob = existingJob
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Job Identity & Rate", locale: locale)) {
                    TextField(L10n.tr("Job Title", locale: locale), text: $name)
                    TextField(L10n.tr("Employer / Client (Optional)", locale: locale), text: $employerName)

                    Picker(L10n.tr("Currency", locale: locale), selection: $currencyCode) {
                        ForEach(AppConstants.supportedCurrencies, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }

                    HStack {
                        Text(L10n.tr("Hourly Rate", locale: locale))
                        Spacer()
                        TextField("24.00", value: $hourlyRate, format: .number.precision(.fractionLength(0...2)))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                    }

                    HStack {
                        Text(L10n.tr("Daily Stipend / Allowance", locale: locale))
                        Spacer()
                        TextField("0.00", value: $dailyExpenseStipend, format: .number.precision(.fractionLength(0...2)))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                    }

                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(JobColorPalette.allCases) { swatch in
                                let isSelected = colorHex == swatch.rawValue
                                Button {
                                    colorHex = swatch.rawValue
                                } label: {
                                    Circle()
                                        .fill(ThemeColors.fromHex(swatch.rawValue))
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(.white, lineWidth: isSelected ? 2.5 : 0)
                                        )
                                        .overlay(
                                            Circle()
                                                .strokeBorder(ThemeColors.textPrimary, lineWidth: isSelected ? 1.5 : 0)
                                                .padding(-2)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(swatch.localizedName(locale: locale))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)
                }

                Section(L10n.tr("Pay Period Schedule", locale: locale)) {
                    Picker(L10n.tr("Frequency", locale: locale), selection: $payPeriodFrequency) {
                        ForEach(PayPeriodFrequency.allCases) { freq in
                            Text(freq.localizedTitle(locale: locale)).tag(freq)
                        }
                    }

                    if payPeriodFrequency.supportsCustomStartWeekday {
                        Picker(L10n.tr("Start Weekday", locale: locale), selection: $payPeriodStartWeekday) {
                            ForEach(PeriodStartWeekday.mondayFirstOrdered) { day in
                                Text(day.localizedTitle(locale: locale)).tag(day)
                            }
                        }
                    }

                    if payPeriodFrequency == .biWeekly {
                        DatePicker(
                            L10n.tr("Pay Period Anchor Date", locale: locale),
                            selection: $payPeriodAnchorDate,
                            displayedComponents: [.date]
                        )
                    }
                }

                Section(L10n.tr("Overtime & Auto Breaks", locale: locale)) {
                    Picker(L10n.tr("Overtime Rule", locale: locale), selection: $overtimeMode) {
                        ForEach(OvertimeRuleMode.allCases) { mode in
                            Text(mode.localizedTitle(locale: locale)).tag(mode)
                        }
                    }

                    if overtimeMode == .dailyOnly || overtimeMode == .dailyAndWeekly {
                        HStack {
                            Text(L10n.tr("Daily OT After (h)", locale: locale))
                            Spacer()
                            TextField("8", value: $dailyOTThreshold, format: .number.precision(.fractionLength(0...1)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                        HStack {
                            Text(L10n.tr("Double Time After (h)", locale: locale))
                            Spacer()
                            TextField("12", value: $doubleTimeThreshold, format: .number.precision(.fractionLength(0...1)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                    }

                    if overtimeMode == .weeklyOnly || overtimeMode == .dailyAndWeekly {
                        HStack {
                            Text(L10n.tr("Weekly OT After (h)", locale: locale))
                            Spacer()
                            TextField("40", value: $weeklyOTThreshold, format: .number.precision(.fractionLength(0...1)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                    }

                    if overtimeMode != .none {
                        HStack {
                            Text(L10n.tr("Overtime Multiplier", locale: locale))
                            Spacer()
                            TextField("1.5", value: $otMultiplier, format: .number.precision(.fractionLength(1...2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                    }

                    Toggle(L10n.tr("Automatic Unpaid Meal Break", locale: locale), isOn: $autoBreakEnabled)
                    if autoBreakEnabled {
                        Stepper(
                            L10n.tr("Deduct %lld min break", locale: locale, arguments: [autoBreakMinutes]),
                            value: $autoBreakMinutes,
                            in: 5...120,
                            step: 5
                        )
                        HStack {
                            Text(L10n.tr("When shift exceeds (h)", locale: locale))
                            Spacer()
                            TextField("6", value: $autoBreakTriggerHours, format: .number.precision(.fractionLength(0...1)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }
                    }
                }

                Section(L10n.tr("After-Tax Net Pay Estimator", locale: locale)) {
                    if storeManager.canUseTaxEstimator() {
                        Picker(L10n.tr("Tax Preset", locale: locale), selection: $taxPreset) {
                            ForEach(TaxFilingPreset.allCases) { preset in
                                Text(preset.localizedTitle(locale: locale)).tag(preset)
                            }
                        }
                        .onChange(of: taxPreset) { _, newPreset in
                            guard newPreset != .custom else { return }
                            let rates = newPreset.defaultRates
                            federalTaxPercent = rates.federal
                            stateTaxPercent = rates.state
                            payrollTaxPercent = rates.payroll
                        }

                        taxPercentField(label: L10n.tr("Federal Withholding (%)", locale: locale), value: $federalTaxPercent)
                        taxPercentField(label: L10n.tr("State / Local Tax (%)", locale: locale), value: $stateTaxPercent)
                        taxPercentField(label: L10n.tr("FICA / Payroll Tax (%)", locale: locale), value: $payrollTaxPercent)
                    } else {
                        Button {
                            let appRouter = router
                            dismiss()
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(350))
                                appRouter.presentPaywallSafely()
                            }
                        } label: {
                            Label(L10n.tr("Upgrade to Pro for Tax Estimator", locale: locale), systemImage: "lock.fill")
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }
                }

                Section(L10n.tr("Work-Site Geofence Reminders", locale: locale)) {
                    if storeManager.canUseGeofenceReminders() {
                        Toggle(L10n.tr("Arrival & Departure Reminders", locale: locale), isOn: $geofenceEnabled)

                        if geofenceEnabled {
                            HStack {
                                TextField(L10n.tr("Search work address...", locale: locale), text: $addressSearchQuery)
                                Button {
                                    Task { @MainActor in
                                        await lookupAddress()
                                    }
                                } label: {
                                    if isGeocoding {
                                        ProgressView()
                                    } else {
                                        Text(L10n.tr("Find", locale: locale))
                                    }
                                }
                                .disabled(isGeocoding || addressSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }

                            Button {
                                preferences.hasRequestedLocationPermission = true
                                geofenceService.requestCurrentLocation()
                            } label: {
                                Label(L10n.tr("Use Current Location Pin", locale: locale), systemImage: "location.fill")
                            }
                            .onChange(of: geofenceService.coordinateRevision) { _, _ in
                                if let coord = geofenceService.lastKnownCoordinate {
                                    applyCoordinate(coord, label: L10n.tr("Current Location", locale: locale))
                                }
                            }

                            switch geofenceService.authorizationStatus {
                            case .authorizedAlways:
                                Label(
                                    L10n.tr("Background arrival & departure alerts are enabled.", locale: locale),
                                    systemImage: "checkmark.shield.fill"
                                )
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.statusActive)
                            case .authorizedWhenInUse:
                                Button {
                                    preferences.hasRequestedLocationPermission = true
                                    geofenceService.requestAlwaysPermission()
                                } label: {
                                    Label(
                                        L10n.tr("Enable Background Geofence Alerts", locale: locale),
                                        systemImage: "location.circle"
                                    )
                                }
                            case .notDetermined:
                                Button {
                                    preferences.hasRequestedLocationPermission = true
                                    geofenceService.requestWhenInUsePermission()
                                } label: {
                                    Label(
                                        L10n.tr("Enable Location for Geofence Alerts", locale: locale),
                                        systemImage: "location.circle"
                                    )
                                }
                            case .denied, .restricted:
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(L10n.tr("Location permission is disabled. Open Settings to enable work-site geofence alerts.", locale: locale))
                                        .font(AppTypography.caption)
                                        .foregroundStyle(ThemeColors.statusBreak)
                                    Button(L10n.tr("Open iOS Settings", locale: locale)) {
                                        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                                            openURL(settingsURL)
                                        }
                                    }
                                    .font(AppTypography.captionBold)
                                }
                            @unknown default:
                                EmptyView()
                            }

                            if let lat = geofenceLatitude, let lon = geofenceLongitude {
                                let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                                Map(position: $mapCameraPosition) {
                                    Marker(
                                        geofenceLocationName.isEmpty ? name : geofenceLocationName,
                                        coordinate: coord
                                    )
                                    MapCircle(center: coord, radius: geofenceRadiusMeters)
                                        .foregroundStyle(ThemeColors.brandPrimary.opacity(0.20))
                                        .stroke(ThemeColors.brandPrimary, lineWidth: 1.5)
                                }
                                .frame(height: 160)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                Slider(
                                    value: $geofenceRadiusMeters,
                                    in: AppConstants.minGeofenceRadiusMeters...AppConstants.maxGeofenceRadiusMeters,
                                    step: 25
                                ) {
                                    Text(L10n.tr("Geofence Radius", locale: locale))
                                }
                                Text(L10n.tr("Radius: %lld meters", locale: locale, arguments: [Int(geofenceRadiusMeters)]))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            if let msg = geofenceStatusMessage ?? geofenceService.locationErrorMessage {
                                Text(msg)
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.statusBreak)
                            }
                        }
                    } else {
                        Button {
                            let appRouter = router
                            dismiss()
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(350))
                                appRouter.presentPaywallSafely()
                            }
                        } label: {
                            Label(L10n.tr("Upgrade to Pro for Geofence Reminders", locale: locale), systemImage: "location.slash.fill")
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }
                }
            }
            .navigationTitle(existingJob == nil ? L10n.tr("New Job Profile", locale: locale) : L10n.tr("Edit Job Profile", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveJob()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                guard !didInitialize else { return }
                didInitialize = true
                if let job = existingJob {
                    name = job.name
                    employerName = job.employerName
                    colorHex = job.colorHex
                    currencyCode = job.currencyCode
                    hourlyRate = job.hourlyRate
                    dailyExpenseStipend = job.dailyExpenseStipend
                    payPeriodFrequency = job.payPeriodFrequency
                    payPeriodStartWeekday = job.payPeriodStartWeekday
                    payPeriodAnchorDate = job.payPeriodAnchorDate
                    overtimeMode = job.overtimeMode
                    dailyOTThreshold = job.dailyOvertimeThresholdHours
                    doubleTimeThreshold = job.doubleTimeThresholdHours
                    weeklyOTThreshold = job.weeklyOvertimeThresholdHours
                    otMultiplier = job.overtimeMultiplier
                    dtMultiplier = job.doubleTimeMultiplier
                    autoBreakEnabled = job.autoBreakEnabled
                    autoBreakTriggerHours = job.autoBreakTriggerHours
                    autoBreakMinutes = job.autoBreakMinutes
                    taxPreset = job.taxPreset
                    federalTaxPercent = job.federalTaxPercent
                    stateTaxPercent = job.stateTaxPercent
                    payrollTaxPercent = job.payrollTaxPercent
                    geofenceEnabled = job.geofenceEnabled
                    geofenceLocationName = job.geofenceLocationName
                    geofenceLatitude = job.geofenceLatitude
                    geofenceLongitude = job.geofenceLongitude
                    geofenceRadiusMeters = job.geofenceRadiusMeters
                    if let lat = job.geofenceLatitude, let lon = job.geofenceLongitude {
                        updateMapCamera(latitude: lat, longitude: lon)
                    }
                } else {
                    currencyCode = preferences.defaultCurrencyCode
                }
            }
        }
    }

    private func taxPercentField(label: String, value: Binding<Double>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("0.0", value: value, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
        }
    }

    @MainActor
    private func lookupAddress() async {
        isGeocoding = true
        geofenceStatusMessage = nil
        defer { isGeocoding = false }
        do {
            let result = try await geofenceService.geocodeAddress(addressSearchQuery)
            applyCoordinate(result.coordinate, label: result.title)
        } catch {
            geofenceStatusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func applyCoordinate(_ coord: CLLocationCoordinate2D, label: String) {
        geofenceLatitude = coord.latitude
        geofenceLongitude = coord.longitude
        geofenceLocationName = label
        updateMapCamera(latitude: coord.latitude, longitude: coord.longitude)
    }

    @MainActor
    private func updateMapCamera(latitude: Double, longitude: Double) {
        let spanMeters = max(400.0, geofenceRadiusMeters * 4.0)
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            latitudinalMeters: spanMeters,
            longitudinalMeters: spanMeters
        )
        mapCameraPosition = .region(region)
    }

    @MainActor
    private func saveJob() {
        let cleanName = JobProfile.sanitizeName(name, locale: locale)
        let safeRate = hourlyRate.isFinite ? max(AppConstants.minHourlyRate, min(AppConstants.maxHourlyRate, hourlyRate)) : AppConstants.defaultHourlyRate
        let safeStipend = dailyExpenseStipend.isFinite ? max(0, dailyExpenseStipend) : 0
        let safeDailyOT = dailyOTThreshold.isFinite ? max(1, min(24, dailyOTThreshold)) : AppConstants.defaultDailyOTThresholdHours
        let safeDoubleOT = doubleTimeThreshold.isFinite ? max(safeDailyOT, min(24, doubleTimeThreshold)) : max(safeDailyOT, AppConstants.defaultDoubleTimeThresholdHours)
        let safeWeeklyOT = weeklyOTThreshold.isFinite ? max(1, min(168, weeklyOTThreshold)) : AppConstants.defaultWeeklyOTThresholdHours
        let safeOTMult = otMultiplier.isFinite ? max(1, min(4, otMultiplier)) : AppConstants.defaultOTMultiplier
        let safeDTMult = dtMultiplier.isFinite ? max(safeOTMult, min(5, dtMultiplier)) : max(safeOTMult, AppConstants.defaultDoubleTimeMultiplier)
        let safeAutoTrigger = autoBreakTriggerHours.isFinite ? max(1, min(24, autoBreakTriggerHours)) : AppConstants.defaultAutoBreakTriggerHours
        let safeFedTax = federalTaxPercent.isFinite ? max(0, min(60, federalTaxPercent)) : AppConstants.defaultFederalTaxPercent
        let safeStateTax = stateTaxPercent.isFinite ? max(0, min(30, stateTaxPercent)) : AppConstants.defaultStateTaxPercent
        let safePayrollTax = payrollTaxPercent.isFinite ? max(0, min(30, payrollTaxPercent)) : AppConstants.defaultPayrollTaxPercent
        let safeRadius = geofenceRadiusMeters.isFinite ? max(AppConstants.minGeofenceRadiusMeters, min(AppConstants.maxGeofenceRadiusMeters, geofenceRadiusMeters)) : AppConstants.defaultGeofenceRadiusMeters

        if let job = existingJob {
            job.name = cleanName
            job.employerName = employerName.trimmingCharacters(in: .whitespacesAndNewlines)
            job.colorHex = colorHex
            job.currencyCode = currencyCode
            job.hourlyRate = safeRate
            job.dailyExpenseStipend = safeStipend
            job.payPeriodFrequency = payPeriodFrequency
            job.payPeriodStartWeekday = payPeriodStartWeekday
            job.payPeriodAnchorDate = payPeriodAnchorDate
            job.overtimeMode = overtimeMode
            job.dailyOvertimeThresholdHours = safeDailyOT
            job.doubleTimeThresholdHours = safeDoubleOT
            job.weeklyOvertimeThresholdHours = safeWeeklyOT
            job.overtimeMultiplier = safeOTMult
            job.doubleTimeMultiplier = safeDTMult
            job.autoBreakEnabled = autoBreakEnabled
            job.autoBreakTriggerHours = safeAutoTrigger
            job.autoBreakMinutes = max(0, min(240, autoBreakMinutes))
            job.taxPreset = taxPreset
            job.federalTaxPercent = safeFedTax
            job.stateTaxPercent = safeStateTax
            job.payrollTaxPercent = safePayrollTax
            job.geofenceEnabled = geofenceEnabled
            job.geofenceLocationName = geofenceLocationName
            job.geofenceLatitude = geofenceLatitude
            job.geofenceLongitude = geofenceLongitude
            job.geofenceRadiusMeters = safeRadius
            preferences.selectedJobID = job.id
        } else {
            let job = JobProfile(
                name: cleanName,
                employerName: employerName,
                colorHex: colorHex,
                currencyCode: currencyCode,
                hourlyRate: safeRate,
                overtimeMode: overtimeMode,
                dailyOvertimeThresholdHours: safeDailyOT,
                doubleTimeThresholdHours: safeDoubleOT,
                weeklyOvertimeThresholdHours: safeWeeklyOT,
                overtimeMultiplier: safeOTMult,
                doubleTimeMultiplier: safeDTMult,
                autoBreakEnabled: autoBreakEnabled,
                autoBreakTriggerHours: safeAutoTrigger,
                autoBreakMinutes: autoBreakMinutes,
                dailyExpenseStipend: safeStipend,
                payPeriodFrequency: payPeriodFrequency,
                payPeriodStartWeekday: payPeriodStartWeekday,
                payPeriodAnchorDate: payPeriodAnchorDate,
                taxPreset: taxPreset,
                federalTaxPercent: safeFedTax,
                stateTaxPercent: safeStateTax,
                payrollTaxPercent: safePayrollTax,
                geofenceEnabled: geofenceEnabled,
                geofenceLocationName: geofenceLocationName,
                geofenceLatitude: geofenceLatitude,
                geofenceLongitude: geofenceLongitude,
                geofenceRadiusMeters: safeRadius,
                isDemo: false
            )
            modelContext.insert(job)
            preferences.selectedJobID = job.id
        }

        try? modelContext.save()
        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
