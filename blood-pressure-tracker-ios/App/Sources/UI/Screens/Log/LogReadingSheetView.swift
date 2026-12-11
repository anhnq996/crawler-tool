import AVFoundation
import ImageIO
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Senior-legible blood pressure entry & editing sheet with large tactile SYS/DIA/PUL inputs,
/// `@FocusState` keyboard toolbar, strict validation (never silently saves 0 or swapped values),
/// and on-device Vision BP Monitor OCR scanner with EXIF orientation mapping & mandatory confirmation.
struct LogReadingSheetView: View {
    private enum VitalField: Hashable {
        case systolic
        case diastolic
        case pulse
        case medication
        case notes
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(BPStoreManager.self) private var storeManager
    @Environment(HealthKitSyncService.self) private var healthKit

    @Query(sort: \BPProfile.createdAt, order: .forward) private var profiles: [BPProfile]

    let initialMode: AppRouter.LogEntryMode
    let editingReading: BPReading?
    let onSaved: () -> Void

    @State private var entryMode: AppRouter.LogEntryMode = .manual
    @State private var systolicText: String = ""
    @State private var diastolicText: String = ""
    @State private var pulseText: String = ""
    @State private var measuredAt: Date = Date()
    @State private var selectedArm: MeasurementArm = .left
    @State private var selectedPosture: MeasurementPosture = .seated
    @State private var selectedTags: Set<ReadingTag> = []
    @State private var medicationNote: String = ""
    @State private var notes: String = ""

    @State private var validationMessage: String? = nil
    @State private var didPopulateInitialState = false

    // OCR Scanner State
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var isScanning = false
    @State private var scanErrorMessage: String? = nil
    @State private var parsedOCRResult: ParsedBPReading? = nil
    @State private var hasConfirmedOCR = false
    @State private var showCameraPicker = false
    @State private var showCameraDeniedAlert = false
    @State private var showPaywallSheet = false

    // AHA Rest Timer & Multi-Reading Averager
    @State private var showAHATools = false
    @State private var restDurationSeconds: Int = 300
    @State private var restRemainingSeconds: Int = 300
    @State private var isRestTimerRunning = false
    @State private var restTimerTask: Task<Void, Never>? = nil
    @State private var capturedSamples: [BPCuffSample] = []

    @FocusState private var focusedField: VitalField?

    private var isEditing: Bool {
        editingReading != nil
    }

    private var activeProfile: BPProfile? {
        ActiveProfileResolver.resolve(profiles: profiles, preferences: preferences)
    }

    private var parsedSystolic: Int? {
        BPFormatting.parseStrictPositiveInt(systolicText)
    }

    private var parsedDiastolic: Int? {
        BPFormatting.parseStrictPositiveInt(diastolicText)
    }

    private var parsedPulse: Int? {
        BPFormatting.parseStrictPositiveInt(pulseText)
    }

    private var liveCategory: BPCategory? {
        guard let sys = parsedSystolic,
              let dia = parsedDiastolic,
              BPFormatting.isValidBloodPressure(systolic: sys, diastolic: dia) else {
            return nil
        }
        return BPCategory.classify(systolic: sys, diastolic: dia)
    }

    private var isLiveLowBP: Bool {
        guard let sys = parsedSystolic,
              let dia = parsedDiastolic,
              BPFormatting.isValidBloodPressure(systolic: sys, diastolic: dia) else {
            return false
        }
        return BPCategory.isLowBloodPressure(systolic: sys, diastolic: dia)
    }

    private var requiresOCRConfirmation: Bool {
        parsedOCRResult != nil && !hasConfirmedOCR
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 16) {
                        if !isEditing {
                            modePicker
                        }

                        if entryMode == .scanner && !isEditing {
                            monitorScannerCard
                        }

                        if let ocr = parsedOCRResult {
                            ocrConfirmationBanner(ocr)
                        }

                        vitalsInputCard

                        if let validationMessage {
                            validationBanner(validationMessage)
                        }

                        if let category = liveCategory {
                            liveCategoryPreviewCard(category: category)
                        }

                        if !isEditing {
                            ahaToolsCard
                        }

                        measurementContextCard
                        tagsCard
                        notesCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)

                stickySaveFooter
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(
                isEditing
                    ? L10n.tr("Edit Reading", locale: locale)
                    : L10n.tr("Log Reading", locale: locale)
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        focusedField = nil
                        dismiss()
                    }
                }

                ToolbarItemGroup(placement: .keyboard) {
                    if focusedField == .systolic {
                        Button(L10n.tr("DIA", locale: locale)) {
                            focusedField = .diastolic
                        }
                        .font(.subheadline.weight(.semibold))
                    } else if focusedField == .diastolic {
                        Button(L10n.tr("PUL", locale: locale)) {
                            focusedField = .pulse
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                populateInitialState()
            }
            .onDisappear {
                stopRestTimer()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await handlePickedPhoto(newItem)
                    selectedPhotoItem = nil
                }
            }
            .fullScreenCover(isPresented: $showCameraPicker) {
                MonitorCameraPicker { capturedImage in
                    Task {
                        await processMonitorImage(capturedImage)
                    }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showPaywallSheet) {
                PaywallView()
                    .environment(\.locale, locale)
            }
            .alert(
                L10n.tr("Camera Access Required", locale: locale),
                isPresented: $showCameraDeniedAlert
            ) {
                Button(L10n.tr("Open Settings", locale: locale)) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("Allow Camera access in Settings to scan your blood pressure monitor screen.", locale: locale))
            }
        }
    }

    // MARK: - Mode Picker

    private var modePicker: some View {
        HStack(spacing: 8) {
            modeChip(
                mode: .manual,
                title: L10n.tr("Log Reading", locale: locale),
                symbol: "keyboard"
            )
            modeChip(
                mode: .scanner,
                title: L10n.tr("Scan Monitor", locale: locale),
                symbol: "camera.viewfinder"
            )
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    private func modeChip(mode: AppRouter.LogEntryMode, title: String, symbol: String) -> some View {
        let isSelected = entryMode == mode
        return Button {
            HapticEngine.selection()
            focusedField = nil
            if reduceMotion {
                entryMode = mode
            } else {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    entryMode = mode
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
            }
            .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? ThemeColors.bgElevated : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - BP Monitor OCR Scanner Card

    private var monitorScannerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.brandTint)
                        .frame(width: 44, height: 44)
                    Image(systemName: "camera.viewfinder")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Scan BP Monitor Screen", locale: locale))
                        .font(PulseTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !storeManager.isPro {
                        Text(
                            storeManager.canUseOCRScan
                                ? L10n.tr("1 free scan remaining", locale: locale)
                                : L10n.tr("Free Preview Used", locale: locale)
                        )
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(storeManager.canUseOCRScan ? ThemeColors.bpNormal : ThemeColors.proGold)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule().fill(storeManager.canUseOCRScan ? ThemeColors.bpNormalBg : ThemeColors.proGoldBg)
                        )
                    }

                    Text(L10n.tr("Take a photo of your digital cuff display to pre-fill numbers. Always confirm before saving.", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("Scans numbers from your external cuff monitor screen only—PulseLog does not measure blood pressure with your camera.", locale: locale))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ThemeColors.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if isScanning {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(L10n.tr("Scanning monitor display...", locale: locale))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                )
            }

            if let scanErrorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(ThemeColors.bpStage1)
                    Text(scanErrorMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.bpStage1Bg)
                )
            }

            if storeManager.canUseOCRScan {
                HStack(spacing: 10) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            HapticEngine.impact(.light)
                            focusedField = nil
                            requestCameraAccessAndOpen()
                        } label: {
                            Label(L10n.tr("Camera", locale: locale), systemImage: "camera.fill")
                        }
                        .buttonStyle(PulsePrimaryButtonStyle())
                        .disabled(isScanning)
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack(spacing: 6) {
                            Image(systemName: "photo.on.rectangle.angled")
                            Text(L10n.tr("Photo Library", locale: locale))
                        }
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.84)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .frame(maxWidth: .infinity, minHeight: 22)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(ThemeColors.brandTint)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(ThemeColors.brandPrimary.opacity(0.20), lineWidth: 1)
                                )
                        )
                    }
                    .disabled(isScanning)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("1 free monitor scan included. Upgrade to Pro for unlimited camera scans.", locale: locale))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        HapticEngine.selection()
                        showPaywallSheet = true
                    } label: {
                        Label(L10n.tr("Unlock Pro", locale: locale), systemImage: "crown.fill")
                    }
                    .buttonStyle(PulsePrimaryButtonStyle(backgroundColor: ThemeColors.proGold))
                }
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Mandatory OCR Confirmation Banner

    private func ocrConfirmationBanner(_ ocr: ParsedBPReading) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: hasConfirmedOCR ? "checkmark.seal.fill" : "exclamationmark.shield.fill")
                    .font(.title3)
                    .foregroundStyle(hasConfirmedOCR ? ThemeColors.bpNormal : ThemeColors.bpStage1)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Verify Scanned Numbers", locale: locale))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("Confirm these numbers match your blood pressure monitor before saving.", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if !ocr.warnings.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(ocr.warnings, id: \.self) { warning in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "info.circle.fill")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.bpStage1)
                                .padding(.top, 1)
                            Text(warning)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(ThemeColors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            Button {
                HapticEngine.selection()
                hasConfirmedOCR.toggle()
                validationMessage = nil
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: hasConfirmedOCR ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .foregroundStyle(hasConfirmedOCR ? ThemeColors.bpNormal : ThemeColors.brandPrimary)
                    Text(L10n.tr("I confirm these numbers match my monitor", locale: locale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer()
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .pulseCard(
            padding: 15,
            cornerRadius: 16,
            fill: hasConfirmedOCR ? ThemeColors.bpNormalBg : ThemeColors.bpElevatedBg,
            border: (hasConfirmedOCR ? ThemeColors.bpNormal : ThemeColors.bpStage1).opacity(0.35),
            showsShadow: false
        )
    }

    // MARK: - Oversized Tactile Vitals Inputs

    private var vitalsInputCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(L10n.tr("Blood Pressure", locale: locale))
                    .font(PulseTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text(L10n.tr("mmHg", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textTertiary)
            }

            HStack(spacing: 10) {
                vitalInputBox(
                    code: L10n.tr("SYS", locale: locale),
                    subtitle: L10n.tr("Systolic", locale: locale),
                    placeholder: "120",
                    text: $systolicText,
                    field: .systolic,
                    accent: ThemeColors.brandPrimary
                )

                vitalInputBox(
                    code: L10n.tr("DIA", locale: locale),
                    subtitle: L10n.tr("Diastolic", locale: locale),
                    placeholder: "80",
                    text: $diastolicText,
                    field: .diastolic,
                    accent: ThemeColors.diastolicTeal
                )

                vitalInputBox(
                    code: L10n.tr("PUL", locale: locale),
                    subtitle: L10n.tr("Pulse", locale: locale),
                    placeholder: "70",
                    text: $pulseText,
                    field: .pulse,
                    accent: ThemeColors.pulseRose
                )
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    private func vitalInputBox(
        code: String,
        subtitle: String,
        placeholder: String,
        text: Binding<String>,
        field: VitalField,
        accent: Color
    ) -> some View {
        let isFocused = focusedField == field
        return VStack(spacing: 6) {
            Text(code)
                .font(.caption.weight(.bold))
                .foregroundStyle(accent)

            TextField(placeholder, text: text)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: field)
                .pulseInputVitalStyle()
                .multilineTextAlignment(.center)
                .foregroundStyle(ThemeColors.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 54)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    isFocused ? accent : ThemeColors.hairlineBorder,
                                    lineWidth: isFocused ? 2 : 1
                                )
                        )
                )
                .onChange(of: text.wrappedValue) { oldValue, newValue in
                    let digitsOnly = String(newValue.filter { $0.isASCII && $0.isNumber }.prefix(3))
                    if digitsOnly != newValue {
                        text.wrappedValue = digitsOnly
                    }
                    validationMessage = nil
                    if field == .systolic && oldValue.count == 2 && digitsOnly.count == 3 {
                        focusedField = .diastolic
                    }
                }

            Text(subtitle)
                .font(.caption2.weight(.medium))
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Validation & Live AHA Preview

    private func validationBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.headline)
                .foregroundStyle(ThemeColors.bpStage2)
            Text(message)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.bpStage2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .pulseCard(
            padding: 13,
            cornerRadius: 14,
            fill: ThemeColors.bpStage2Bg,
            border: ThemeColors.bpStage2.opacity(0.32),
            showsShadow: false
        )
    }

    private func liveCategoryPreviewCard(category: BPCategory) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                BPCategoryBadge(category: category)
                if isLiveLowBP {
                    LowBPBadge()
                }
                Spacer()
                Text(category.thresholdRangeText)
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textTertiary)
            }

            Text(L10n.tr(category.localizedGuidanceKey, locale: locale))
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if isLiveLowBP {
                Text(L10n.tr("This reading is below 90/60 mmHg. If you feel dizzy or faint, rest and consult a healthcare professional.", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.lowBP)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pulseCard(
            padding: 14,
            cornerRadius: 16,
            fill: ThemeColors.background(for: category).opacity(0.55),
            border: ThemeColors.foreground(for: category).opacity(0.28),
            showsShadow: false
        )
    }

    // MARK: - AHA Rest Timer & Multi-Reading Averager

    private var canAddCurrentSample: Bool {
        guard let sys = parsedSystolic,
              let dia = parsedDiastolic,
              BPFormatting.isValidBloodPressure(systolic: sys, diastolic: dia) else {
            return false
        }
        let trimmedPulse = pulseText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedPulse.isEmpty { return true }
        guard let p = BPFormatting.parseStrictPositiveInt(trimmedPulse) else { return false }
        return BPFormatting.isValidPulse(p)
    }

    private var averagedSampleResult: BPCuffSample? {
        BPAnalytics.averageSamples(capturedSamples)
    }

    private var ahaToolsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                HapticEngine.selection()
                if reduceMotion {
                    showAHATools.toggle()
                } else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        showAHATools.toggle()
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "timer")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                    Text(L10n.tr("AHA Guide & Multi-Reading Average", locale: locale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 6)
                    if isRestTimerRunning {
                        Text(formattedCountdown(restRemainingSeconds))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.bpNormal)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ThemeColors.bpNormalBg))
                    } else if !capturedSamples.isEmpty {
                        Text("\(capturedSamples.count)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ThemeColors.brandTint))
                    }
                    Image(systemName: showAHATools ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ThemeColors.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showAHATools {
                Divider().overlay(ThemeColors.hairlineBorder)

                // Rest Timer Section
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L10n.tr("Rest Timer", locale: locale))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        HStack(spacing: 6) {
                            restPresetChip(seconds: 60, title: L10n.tr("1 min", locale: locale))
                            restPresetChip(seconds: 300, title: L10n.tr("5 min", locale: locale))
                        }
                    }

                    HStack(spacing: 12) {
                        Text(formattedCountdown(restRemainingSeconds))
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(restRemainingSeconds == 0 ? ThemeColors.bpNormal : ThemeColors.textPrimary)

                        Spacer()

                        Button {
                            HapticEngine.impact(.light)
                            if isRestTimerRunning {
                                stopRestTimer()
                            } else {
                                startRestTimer()
                            }
                        } label: {
                            Label(
                                isRestTimerRunning ? L10n.tr("Stop", locale: locale) : L10n.tr("Start", locale: locale),
                                systemImage: isRestTimerRunning ? "pause.fill" : "play.fill"
                            )
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(isRestTimerRunning ? ThemeColors.bpStage1 : ThemeColors.brandPrimary)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().overlay(ThemeColors.hairlineBorder)

                // Multi-Reading Averager Section
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L10n.tr("Multi-Reading Average", locale: locale))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        if !capturedSamples.isEmpty {
                            Button(L10n.tr("Clear", locale: locale)) {
                                HapticEngine.selection()
                                capturedSamples.removeAll()
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }

                    if !capturedSamples.isEmpty {
                        TagFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                            ForEach(Array(capturedSamples.enumerated()), id: \.element.id) { idx, sample in
                                Button {
                                    HapticEngine.selection()
                                    capturedSamples.removeAll { $0.id == sample.id }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("#\(idx + 1) \(BPFormatting.formatReading(systolic: sample.systolic, diastolic: sample.diastolic))")
                                            .font(.caption.weight(.semibold))
                                            .monospacedDigit()
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption2)
                                    }
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(ThemeColors.brandTint))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        Button {
                            addCurrentReadingToSamples()
                        } label: {
                            Label(L10n.tr("Add to Average", locale: locale), systemImage: "plus")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(PulseSecondaryButtonStyle())
                        .disabled(!canAddCurrentSample || capturedSamples.count >= 5)

                        if capturedSamples.count >= 2, let avg = averagedSampleResult {
                            Button {
                                applyAveragedSample(avg)
                            } label: {
                                Text("\(L10n.tr("Apply Average", locale: locale)) (\(BPFormatting.formatReading(systolic: avg.systolic, diastolic: avg.diastolic)))")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(PulseSecondaryButtonStyle(tint: ThemeColors.bpNormal, background: ThemeColors.bpNormalBg))
                        }
                    }
                }
            }
        }
        .pulseCard(padding: 15, cornerRadius: 18)
    }

    private func restPresetChip(seconds: Int, title: String) -> some View {
        let isSelected = restDurationSeconds == seconds
        return Button {
            HapticEngine.selection()
            stopRestTimer()
            restDurationSeconds = seconds
            restRemainingSeconds = seconds
        } label: {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(isSelected ? ThemeColors.brandPrimary : ThemeColors.bgSubtle)
                )
        }
        .buttonStyle(.plain)
    }

    private func formattedCountdown(_ totalSeconds: Int) -> String {
        let mins = max(0, totalSeconds) / 60
        let secs = max(0, totalSeconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }

    private func startRestTimer() {
        stopRestTimer()
        if restRemainingSeconds <= 0 {
            restRemainingSeconds = restDurationSeconds
        }
        isRestTimerRunning = true
        restTimerTask = Task { @MainActor in
            while !Task.isCancelled && restRemainingSeconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { break }
                restRemainingSeconds = max(0, restRemainingSeconds - 1)
                if restRemainingSeconds == 0 {
                    isRestTimerRunning = false
                    HapticEngine.success()
                    break
                }
            }
        }
    }

    private func stopRestTimer() {
        restTimerTask?.cancel()
        restTimerTask = nil
        isRestTimerRunning = false
    }

    private func addCurrentReadingToSamples() {
        guard let sys = parsedSystolic,
              let dia = parsedDiastolic,
              BPFormatting.isValidBloodPressure(systolic: sys, diastolic: dia) else {
            return
        }
        let trimmedPulse = pulseText.trimmingCharacters(in: .whitespacesAndNewlines)
        let validPulse: Int?
        if trimmedPulse.isEmpty {
            validPulse = nil
        } else if let p = BPFormatting.parseStrictPositiveInt(trimmedPulse), BPFormatting.isValidPulse(p) {
            validPulse = p
        } else {
            return
        }

        HapticEngine.selection()
        capturedSamples.append(BPCuffSample(systolic: sys, diastolic: dia, pulse: validPulse))
        systolicText = ""
        diastolicText = ""
        pulseText = ""
        focusedField = .systolic
    }

    private func applyAveragedSample(_ avg: BPCuffSample) {
        HapticEngine.success()
        systolicText = "\(avg.systolic)"
        diastolicText = "\(avg.diastolic)"
        pulseText = avg.pulse.map(String.init) ?? ""
        validationMessage = nil
        focusedField = nil
    }

    // MARK: - Date, Arm & Posture

    private var measurementContextCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            DatePicker(
                L10n.tr("Measured At", locale: locale),
                selection: $measuredAt,
                in: ...Date().addingTimeInterval(300),
                displayedComponents: [.date, .hourAndMinute]
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(ThemeColors.textPrimary)

            Divider().overlay(ThemeColors.hairlineBorder)

            HStack {
                Text(L10n.tr("Arm", locale: locale))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Picker(L10n.tr("Arm", locale: locale), selection: $selectedArm) {
                    ForEach(MeasurementArm.allCases) { arm in
                        Text(L10n.tr(arm.localizedTitleKey, locale: locale)).tag(arm)
                    }
                }
                .pickerStyle(.menu)
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            HStack {
                Text(L10n.tr("Posture", locale: locale))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Picker(L10n.tr("Posture", locale: locale), selection: $selectedPosture) {
                    ForEach(MeasurementPosture.allCases) { posture in
                        Text(L10n.tr(posture.localizedTitleKey, locale: locale)).tag(posture)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Context Tags

    private var tagsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Tags", locale: locale))
                .font(PulseTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            TagFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(ReadingTag.allCases) { tag in
                    let isSelected = selectedTags.contains(tag)
                    Button {
                        HapticEngine.selection()
                        if isSelected {
                            selectedTags.remove(tag)
                        } else {
                            selectedTags.insert(tag)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tag.sfSymbol)
                                .font(.caption2.weight(.semibold))
                            Text(L10n.tr(tag.localizedTitleKey, locale: locale))
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? ThemeColors.brandPrimary : ThemeColors.bgSubtle)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Medication & Notes

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Medication & Notes", locale: locale))
                .font(PulseTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            TextField(
                L10n.tr("Medication Note (Optional)", locale: locale),
                text: $medicationNote
            )
            .focused($focusedField, equals: .medication)
            .textInputAutocapitalization(.sentences)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThemeColors.bgSubtle)
            )

            TextField(
                L10n.tr("Notes (Optional)", locale: locale),
                text: $notes,
                axis: .vertical
            )
            .lineLimit(2...4)
            .focused($focusedField, equals: .notes)
            .textInputAutocapitalization(.sentences)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThemeColors.bgSubtle)
            )
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Sticky Save Footer

    private var stickySaveFooter: some View {
        GlassChromeBar {
            Button {
                saveReading()
            } label: {
                Text(L10n.tr("Save", locale: locale))
            }
            .buttonStyle(PulsePrimaryButtonStyle())
        }
    }

    // MARK: - State Setup & Validation / Save

    private func populateInitialState() {
        guard !didPopulateInitialState else { return }
        didPopulateInitialState = true

        if let editing = editingReading {
            entryMode = .manual
            systolicText = "\(editing.systolic)"
            diastolicText = "\(editing.diastolic)"
            pulseText = editing.pulse.map(String.init) ?? ""
            measuredAt = editing.measuredAt
            selectedArm = editing.arm
            selectedPosture = editing.posture
            selectedTags = Set(editing.tags)
            medicationNote = editing.medicationNote
            notes = editing.notes
        } else {
            entryMode = initialMode
            selectedArm = preferences.defaultArm
            selectedPosture = preferences.defaultPosture
            let bucket = TimeOfDayBucket.bucket(for: Date())
            if bucket == .morning {
                selectedTags.insert(.morning)
            } else if bucket == .evening {
                selectedTags.insert(.evening)
            }
        }
    }

    private func saveReading() {
        focusedField = nil
        validationMessage = nil

        guard let sys = parsedSystolic,
              let dia = parsedDiastolic,
              (AppConstants.minSystolic...AppConstants.maxSystolic).contains(sys),
              (AppConstants.minDiastolic...AppConstants.maxDiastolic).contains(dia) else {
            HapticEngine.error()
            validationMessage = L10n.tr("Enter valid Systolic (50–300) and Diastolic (30–200) values.", locale: locale)
            return
        }

        guard sys > dia else {
            HapticEngine.error()
            validationMessage = L10n.tr("Systolic must be higher than Diastolic.", locale: locale)
            return
        }

        let trimmedPulse = pulseText.trimmingCharacters(in: .whitespacesAndNewlines)
        let validatedPulse: Int?
        if trimmedPulse.isEmpty {
            validatedPulse = nil
        } else if let parsed = BPFormatting.parseStrictPositiveInt(trimmedPulse),
                  BPFormatting.isValidPulse(parsed) {
            validatedPulse = parsed
        } else {
            HapticEngine.error()
            validationMessage = L10n.tr("Pulse must be between 30 and 250 bpm.", locale: locale)
            return
        }

        if requiresOCRConfirmation {
            HapticEngine.warning()
            validationMessage = L10n.tr("Confirm these numbers match your blood pressure monitor before saving.", locale: locale)
            return
        }

        if let existing = editingReading {
            existing.updateVitals(systolic: sys, diastolic: dia, pulse: validatedPulse)
            existing.measuredAt = measuredAt
            existing.arm = selectedArm
            existing.posture = selectedPosture
            existing.tags = Array(selectedTags)
            existing.medicationNote = medicationNote.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.updatedAt = Date()
            try? modelContext.save()

            if existing.healthKitSampleID == nil
                && preferences.healthKitAutoSyncEnabled
                && storeManager.canUseHealthKitSync()
                && healthKit.isAuthorized {
                let savedReading = existing
                let hkService = healthKit
                let ctx = modelContext
                Task { @MainActor in
                    if let sampleID = try? await hkService.saveReading(savedReading) {
                        savedReading.healthKitSampleID = sampleID
                        try? ctx.save()
                    }
                }
            }
        } else {
            let targetProfile = activeProfile ?? DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
            if preferences.selectedProfileID == nil {
                preferences.selectedProfileID = targetProfile.id
            }

            let reading = BPReading(
                profileID: targetProfile.id,
                systolic: sys,
                diastolic: dia,
                pulse: validatedPulse,
                measuredAt: measuredAt,
                arm: selectedArm,
                posture: selectedPosture,
                tags: Array(selectedTags),
                medicationNote: medicationNote,
                notes: notes
            )
            modelContext.insert(reading)
            try? modelContext.save()

            if preferences.healthKitAutoSyncEnabled
                && storeManager.canUseHealthKitSync()
                && healthKit.isAuthorized {
                let savedReading = reading
                let hkService = healthKit
                let ctx = modelContext
                Task { @MainActor in
                    if let sampleID = try? await hkService.saveReading(savedReading) {
                        savedReading.healthKitSampleID = sampleID
                        try? ctx.save()
                    }
                }
            }
        }

        HapticEngine.success()
        onSaved()
        dismiss()
    }

    // MARK: - Camera Permission & EXIF-Aware Vision OCR Pipeline

    private func requestCameraAccessAndOpen() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCameraPicker = true
        case .notDetermined:
            Task { @MainActor in
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                if granted {
                    showCameraPicker = true
                } else {
                    showCameraDeniedAlert = true
                }
            }
        case .denied, .restricted:
            showCameraDeniedAlert = true
        @unknown default:
            showCameraDeniedAlert = true
        }
    }

    private func handlePickedPhoto(_ item: PhotosPickerItem) async {
        scanErrorMessage = nil
        isScanning = true
        defer { isScanning = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data) else {
                scanErrorMessage = L10n.tr("No readable numbers were found on the blood pressure monitor.", locale: locale)
                return
            }
            await processMonitorImage(uiImage)
        } catch {
            scanErrorMessage = L10n.tr("No readable numbers were found on the blood pressure monitor.", locale: locale)
        }
    }

    private func processMonitorImage(_ image: UIImage) async {
        scanErrorMessage = nil
        isScanning = true
        defer { isScanning = false }

        let cgImage: CGImage
        let orientation: CGImagePropertyOrientation

        if let rawCG = image.cgImage {
            cgImage = rawCG
            orientation = cgImageOrientation(from: image.imageOrientation)
        } else if let uprightCG = renderedUprightCGImage(from: image) {
            cgImage = uprightCG
            orientation = .up
        } else {
            scanErrorMessage = L10n.tr("No readable numbers were found on the blood pressure monitor.", locale: locale)
            return
        }

        var preferredLanguages = Locale.preferredLanguages
        let selectedLang = preferences.selectedLanguageCode
        if selectedLang != AppLanguages.systemCode {
            preferredLanguages.removeAll { $0 == selectedLang }
            preferredLanguages.insert(selectedLang, at: 0)
        }

        do {
            let parsed = try await BPMonitorOCRService.shared.scanMonitor(
                from: cgImage,
                orientation: orientation,
                preferredLanguages: preferredLanguages
            )

            if parsed.isPhysiologicallyValid, let sys = parsed.systolic, let dia = parsed.diastolic {
                storeManager.recordOCRScanUsage()
                systolicText = "\(sys)"
                diastolicText = "\(dia)"
                pulseText = parsed.pulse.map(String.init) ?? ""
                parsedOCRResult = parsed
                hasConfirmedOCR = false
                validationMessage = nil
                HapticEngine.success()
            } else {
                HapticEngine.warning()
                scanErrorMessage = parsed.warnings.first
                    ?? L10n.tr("Could not reliably identify Systolic and Diastolic values. Please verify and enter manually.", locale: locale)
            }
        } catch {
            HapticEngine.warning()
            scanErrorMessage = error.localizedDescription
        }
    }

    private func renderedUprightCGImage(from image: UIImage) -> CGImage? {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return rendered.cgImage
    }

    private func cgImageOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

// MARK: - Safe Camera Image Picker

private struct MonitorCameraPicker: UIViewControllerRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    let onCapture: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: MonitorCameraPicker

        init(parent: MonitorCameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onCapture(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
