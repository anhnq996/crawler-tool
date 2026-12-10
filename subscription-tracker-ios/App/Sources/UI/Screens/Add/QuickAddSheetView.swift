import AVFoundation
import ImageIO
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Quick Add sheet supporting 3 seamless flows:
/// 1. 60+ Regional Service Catalog
/// 2. On-Device Smart Scan (single receipt prefill + multi-row Apple Subscriptions bulk import)
/// 3. Custom Subscription Form
struct QuickAddSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    let initialMode: AppRouter.QuickAddMode
    let onSaved: () -> Void

    @State private var selectedMode: AppRouter.QuickAddMode
    @State private var searchText = ""
    @State private var selectedCategory: ServiceCategory? = nil
    @State private var selectedTemplate: ServiceTemplate? = nil
    @State private var parsedSingleCandidate: ParsedSubscriptionCandidate? = nil
    @State private var bulkCandidates: [ParsedSubscriptionCandidate] = []
    @State private var selectedBulkIDs: Set<UUID> = []
    @State private var showBulkImportSheet = false

    // Smart Scan state
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showCameraPicker = false
    @State private var isScanning = false
    @State private var scanErrorMessage: String? = nil
    @State private var showPaywall = false
    @State private var showCameraDeniedAlert = false

    init(initialMode: AppRouter.QuickAddMode = .catalog, onSaved: @escaping () -> Void = {}) {
        self.initialMode = initialMode
        self.onSaved = onSaved
        self._selectedMode = State(initialValue: initialMode)
    }

    private var activeSlotCount: Int {
        allItems.filter { $0.status == .active || $0.status == .trial }.count
    }

    private var canAddMore: Bool {
        revenueCat.canAddActiveSubscription(currentActiveCount: activeSlotCount)
    }

    private var catalogItems: [ServiceTemplate] {
        let base = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ServiceCatalog.sortedForCurrentRegion(preferences.effectiveLocale)
            : ServiceCatalog.search(searchText, locale: preferences.effectiveLocale)
        if let selectedCategory {
            return base.filter { $0.category == selectedCategory }
        }
        return base
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Mode Segmented Bar
                Picker("Add mode", selection: $selectedMode) {
                    Text("Catalog").tag(AppRouter.QuickAddMode.catalog)
                    Text("Smart Scan").tag(AppRouter.QuickAddMode.scanner)
                    Text("Custom").tag(AppRouter.QuickAddMode.custom)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)
                .background(ThemeColors.bgPrimary)

                // Free-tier slot warning banner if at cap
                if !canAddMore {
                    freeSlotLimitBanner
                }

                // Active Mode Content
                Group {
                    switch selectedMode {
                    case .catalog:
                        catalogView
                    case .scanner:
                        smartScanView
                    case .custom:
                        SubscriptionFormView(mode: .custom, embedded: true) {
                            onSaved()
                            dismiss()
                        }
                    }
                }
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle("Add Subscription")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(item: $selectedTemplate) { template in
                SubscriptionFormView(mode: .template(template), embedded: false) {
                    onSaved()
                    dismiss()
                }
            }
            .navigationDestination(item: $parsedSingleCandidate) { candidate in
                SubscriptionFormView(mode: .parsed(candidate), embedded: false) {
                    onSaved()
                    dismiss()
                }
            }
            .sheet(isPresented: $showCameraPicker) {
                CameraImagePicker { image in
                    let orientation = cgImageOrientation(from: image.imageOrientation)
                    if let cgImage = image.cgImage {
                        Task { await runOCR(on: cgImage, orientation: orientation) }
                    } else if let fallbackCG = renderedUprightCGImage(from: image) {
                        Task { await runOCR(on: fallbackCG, orientation: .up) }
                    }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showBulkImportSheet) {
                BulkImportConfirmationSheet(
                    candidates: bulkCandidates,
                    selectedIDs: $selectedBulkIDs,
                    remainingFreeSlots: revenueCat.isPro ? nil : max(0, AppConstants.freeActiveLimit - activeSlotCount),
                    onUpgrade: {
                        showBulkImportSheet = false
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(350))
                            showPaywall = true
                        }
                    },
                    onImport: { selected in
                        importBulkCandidates(selected)
                    }
                )
                .environment(\.locale, locale)
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
                    .environment(\.locale, locale)
            }
            .alert("Camera Access Needed", isPresented: $showCameraDeniedAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow camera access for Kanso in iOS Settings to scan receipts directly, or choose a screenshot from Photos.")
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await handlePickedPhoto(newItem)
                    selectedPhotoItem = nil
                }
            }
        }
    }

    // MARK: - Free Limit Banner

    private var freeSlotLimitBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "crown.fill")
                .foregroundStyle(ThemeColors.proGold)
            VStack(alignment: .leading, spacing: 1) {
                Text("Free limit reached (\(activeSlotCount)/\(AppConstants.freeActiveLimit) active)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Text("Cancel an item or unlock Lifetime Pro for unlimited tracking.")
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
            Spacer(minLength: 4)
            Button("Upgrade") {
                HapticEngine.selection()
                showPaywall = true
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(ThemeColors.brandPrimary))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ThemeColors.proGoldBg)
    }

    // MARK: - Mode 1: Searchable 60+ Service Catalog

    private var catalogView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Search Bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(ThemeColors.textTertiary)
                    TextField("Search 60+ services (Netflix, ChatGPT, Spotify...)", text: $searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(ThemeColors.textTertiary)
                        }
                        .accessibilityLabel(L10n.tr("Clear search", locale: locale))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.bgElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                        )
                )

                // Category Chips
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        catalogCategoryChip(title: L10n.tr("All", locale: locale), category: nil)
                        ForEach(ServiceCategory.allCases) { category in
                            catalogCategoryChip(title: category.localizedDisplayName, category: category)
                        }
                    }
                }
                .scrollIndicators(.hidden)

                // Quick Smart Scan Banner
                Button {
                    HapticEngine.selection()
                    if reduceMotion {
                        selectedMode = .scanner
                    } else {
                        withAnimation { selectedMode = .scanner }
                    }
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(ThemeColors.brandTint)
                                .frame(width: 40, height: 40)
                            Image(systemName: "doc.viewfinder.fill")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Import from Apple Subscriptions screenshot")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.textPrimary)
                                .multilineTextAlignment(.leading)
                            Text("On-device OCR detects multiple items at once")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                    .kansoCard(padding: 12, cornerRadius: 14)
                }
                .buttonStyle(KansoCardPressStyle())

                // Service List
                LazyVStack(spacing: 8) {
                    ForEach(catalogItems) { template in
                        Button {
                            if !canAddMore {
                                HapticEngine.warning()
                                showPaywall = true
                            } else {
                                HapticEngine.selection()
                                selectedTemplate = template
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ServiceBrandAvatar(
                                    brandColorHex: template.brandColorHex,
                                    iconSymbol: template.iconSymbol,
                                    monogram: String(template.name.prefix(2)),
                                    size: 40
                                )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(template.name)
                                        .font(.headline)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                        .lineLimit(1)
                                    Text(template.category.localizedDisplayName)
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text(template.defaultCycle.localizedDisplayName)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(ThemeColors.textTertiary)

                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textTertiary)
                            }
                            .kansoCard(padding: 12, cornerRadius: 14, showsShadow: false)
                        }
                        .buttonStyle(KansoCardPressStyle())
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    private func catalogCategoryChip(title: String, category: ServiceCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            HapticEngine.selection()
            selectedCategory = category
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? ThemeColors.brandPrimary : ThemeColors.bgSubtle)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Mode 2: On-Device Smart Scan (Vision OCR + Bulk Import)

    private var smartScanView: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Hero Illustration Card
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(ThemeColors.brandTint)
                            .frame(width: 72, height: 72)
                        if isScanning {
                            ProgressView()
                                .controlSize(.large)
                                .tint(ThemeColors.brandPrimary)
                        } else {
                            Image(systemName: "doc.viewfinder.fill")
                                .font(.largeTitle.weight(.semibold))
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }

                    Text("Smart Scan Receipts & Screenshots")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text("Pick a receipt photo or a screenshot of iOS Settings → Apple Account → Subscriptions. Kanso extracts names, prices, and renewal dates automatically.")
                        .font(.subheadline)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    // Privacy & Free Quota Pill
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(ThemeColors.urgencySafe)
                        Text("100% On-Device Vision OCR · Never Uploaded")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.urgencySafe)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(ThemeColors.urgencySafeBg))
                }
                .frame(maxWidth: .infinity)
                .kansoCard(padding: 20, cornerRadius: 20)

                // Quota status for Free users
                if !revenueCat.isPro {
                    HStack(spacing: 10) {
                        Image(systemName: revenueCat.canUseSmartScan ? "gift.fill" : "sparkles")
                            .foregroundStyle(ThemeColors.brandPrimary)
                        VStack(alignment: .leading, spacing: 2) {
                            if revenueCat.canUseSmartScan {
                                Text("1 complimentary Smart Scan included")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text("Try on-device scanning free before upgrading to Pro.")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            } else {
                                Text("Free Smart Scan used")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text("Unlock Lifetime Pro for unlimited single & bulk scans.")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                        Spacer()
                        if !revenueCat.canUseSmartScan {
                            Button("Unlock") {
                                showPaywall = true
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(ThemeColors.brandPrimary))
                        }
                    }
                    .kansoCard(padding: 14, cornerRadius: 16)
                }

                // Error alert inline
                if let scanErrorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(ThemeColors.urgencyWarning)
                        Text(scanErrorMessage)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                    .kansoCard(
                        padding: 14,
                        cornerRadius: 14,
                        fill: ThemeColors.urgencyWarningBg,
                        border: ThemeColors.urgencyWarning.opacity(0.3),
                        showsShadow: false
                    )
                }

                // Action Buttons
                VStack(spacing: 12) {
                    if revenueCat.canUseSmartScan {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            HStack(spacing: 8) {
                                Image(systemName: "photo.on.rectangle.angled")
                                Text("Choose Screenshot or Receipt")
                            }
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(ThemeColors.brandPrimary)
                            )
                        }
                        .disabled(isScanning)

                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                HapticEngine.impact(.light)
                                requestCameraAccessAndOpen()
                            } label: {
                                Label("Scan with Camera", systemImage: "camera.fill")
                            }
                            .buttonStyle(KansoSecondaryButtonStyle())
                            .disabled(isScanning)
                        }
                    } else {
                        Button {
                            HapticEngine.selection()
                            showPaywall = true
                        } label: {
                            Label("Unlock Unlimited Smart Scans", systemImage: "sparkles")
                        }
                        .buttonStyle(KansoPrimaryButtonStyle())
                    }
                }

                // How Bulk Import Works Card
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pro tip: Bulk Import from iOS Settings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)

                    HStack(alignment: .top, spacing: 10) {
                        Text("1")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(ThemeColors.brandTint))
                        Text("Open iOS Settings → Apple Account → Subscriptions and take a screenshot.")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    HStack(alignment: .top, spacing: 10) {
                        Text("2")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(ThemeColors.brandTint))
                        Text("Choose that screenshot above to detect and import multiple plans in one tap.")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    // Try interactive demo parser preview (great for testing & first-time discovery)
                    Button {
                        runSampleBulkScanPreview()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "wand.and.stars")
                            Text("Preview Sample Apple Subscriptions Import")
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.top, 4)
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .kansoCard(padding: 16, cornerRadius: 16)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - OCR Pipeline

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
                scanErrorMessage = L10n.tr("Could not read the selected image. Try another screenshot or photo.", locale: locale)
                return
            }
            if let cgImage = uiImage.cgImage {
                let orientation = cgImageOrientation(from: uiImage.imageOrientation)
                await runOCR(on: cgImage, orientation: orientation)
            } else if let fallbackCG = renderedUprightCGImage(from: uiImage) {
                await runOCR(on: fallbackCG, orientation: .up)
            } else {
                scanErrorMessage = L10n.tr("Could not read the selected image. Try another screenshot or photo.", locale: locale)
            }
        } catch {
            scanErrorMessage = L10n.tr("Unable to load that image. Please try again.", locale: locale)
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

    private func runOCR(on cgImage: CGImage, orientation: CGImagePropertyOrientation = .up) async {
        scanErrorMessage = nil
        isScanning = true
        defer { isScanning = false }

        var preferredLanguages = Locale.preferredLanguages
        let selectedLang = preferences.selectedLanguageCode
        if selectedLang != AppLanguages.systemCode {
            preferredLanguages.removeAll { $0 == selectedLang }
            preferredLanguages.insert(selectedLang, at: 0)
        }

        do {
            let ocr = ReceiptOCRService()
            let lines = try await ocr.recognizeLines(
                from: cgImage,
                orientation: orientation,
                preferredLanguages: preferredLanguages
            )
            let candidates = ReceiptParser.parse(
                lines: lines,
                defaultCurrency: preferences.baseCurrencyCode,
                referenceDate: Date()
            )
            handleParsedCandidates(candidates, recordUsage: true)
        } catch {
            scanErrorMessage = L10n.tr("No subscription text could be read from this image. Try a clearer screenshot or enter manually.", locale: locale)
        }
    }

    private func runSampleBulkScanPreview() {
        HapticEngine.impact(.light)
        let now = Date()
        let cal = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy"

        let date1 = formatter.string(from: cal.date(byAdding: .day, value: 7, to: now) ?? now)
        let date2 = formatter.string(from: cal.date(byAdding: .day, value: 13, to: now) ?? now)
        let date3 = formatter.string(from: cal.date(byAdding: .day, value: 21, to: now) ?? now)

        let sampleLines = [
            "Subscriptions",
            "ACTIVE",
            "ChatGPT Plus",
            "$20.00/month · Renews \(date1)",
            "Spotify Premium",
            "$11.99/month · Renews \(date2)",
            "iCloud+ 200GB",
            "$2.99/month · Renews \(date3)"
        ]
        let candidates = ReceiptParser.parse(
            lines: sampleLines,
            defaultCurrency: preferences.baseCurrencyCode,
            referenceDate: now
        )
        handleParsedCandidates(candidates, recordUsage: false)
    }

    private func handleParsedCandidates(_ candidates: [ParsedSubscriptionCandidate], recordUsage: Bool) {
        guard !candidates.isEmpty else {
            HapticEngine.warning()
            scanErrorMessage = L10n.tr("We couldn't detect a subscription amount or service name. Try cropping closer or use Custom entry.", locale: locale)
            return
        }

        if recordUsage {
            revenueCat.recordSmartScanUsage()
        }
        HapticEngine.success()

        if candidates.count == 1, let single = candidates.first {
            if !canAddMore {
                showPaywall = true
            } else {
                parsedSingleCandidate = single
            }
        } else {
            bulkCandidates = candidates
            selectedBulkIDs = Set(candidates.map(\.id))
            showBulkImportSheet = true
        }
    }

    private func importBulkCandidates(_ selected: [ParsedSubscriptionCandidate]) {
        guard !selected.isEmpty else { return }
        let now = Date()

        for candidate in selected {
            let template = ServiceCatalog.template(byID: candidate.matchedTemplateID)
            let item = SubscriptionItem()
            item.name = candidate.merchantName
            item.templateID = candidate.matchedTemplateID
            item.category = template?.category ?? .other
            item.amount = candidate.amount ?? Decimal(0)
            item.currencyCode = candidate.currencyCode
            item.billingCycle = candidate.billingCycle
            item.status = candidate.isTrial ? .trial : .active
            item.billingPlatform = candidate.billingPlatform
            item.startDate = now
            let nextDate = candidate.detectedDate ?? candidate.billingCycle.nextDate(from: now, calendar: .current)
            item.nextRenewalDate = nextDate
            item.trialEndDate = candidate.isTrial ? nextDate : nil
            item.reminderOffsetsMinutes = candidate.isTrial
                ? preferences.defaultTrialReminderMinutes
                : preferences.defaultSubReminderMinutes
            item.iconSymbol = template?.iconSymbol ?? item.category.sfSymbol
            item.brandColorHex = template?.brandColorHex ?? item.category.accentHex
            item.cancelURLString = template?.manageURLString
            item.createdAt = now
            item.updatedAt = now
            modelContext.insert(item)
        }

        try? modelContext.save()
        HapticEngine.success()
        showBulkImportSheet = false
        onSaved()
        dismiss()
    }
}

// MARK: - Multi-Row Apple Subscriptions Bulk Import Sheet

private struct BulkImportConfirmationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let candidates: [ParsedSubscriptionCandidate]
    @Binding var selectedIDs: Set<UUID>
    let remainingFreeSlots: Int?
    let onUpgrade: () -> Void
    let onImport: ([ParsedSubscriptionCandidate]) -> Void

    private var selectedCandidates: [ParsedSubscriptionCandidate] {
        candidates.filter { selectedIDs.contains($0.id) }
    }

    private var exceedsFreeSlots: Bool {
        guard let remaining = remainingFreeSlots else { return false }
        return selectedCandidates.count > remaining
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.brandPrimary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Detected \(candidates.count) subscriptions")
                                    .font(.headline)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text("Select the ones you want to import. Billing platform is auto-set to Apple App Store where detected.")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                        .listRowBackground(ThemeColors.brandTint)
                    }

                    Section("Detected Items") {
                        ForEach(candidates) { candidate in
                            let isSelected = selectedIDs.contains(candidate.id)
                            let template = ServiceCatalog.template(byID: candidate.matchedTemplateID)

                            Button {
                                HapticEngine.selection()
                                if isSelected {
                                    selectedIDs.remove(candidate.id)
                                } else {
                                    selectedIDs.insert(candidate.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textTertiary)

                                    ServiceBrandAvatar(
                                        brandColorHex: template?.brandColorHex ?? "#1D4ED8",
                                        iconSymbol: template?.iconSymbol ?? "creditcard.fill",
                                        monogram: String(candidate.merchantName.prefix(2)),
                                        size: 36
                                    )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(candidate.merchantName)
                                            .font(.headline)
                                            .foregroundStyle(ThemeColors.textPrimary)
                                        HStack(spacing: 6) {
                                            Text(candidate.billingPlatform.displayName)
                                                .font(.caption)
                                                .foregroundStyle(ThemeColors.textSecondary)
                                            if candidate.isTrial {
                                                Text("Trial")
                                                    .font(.caption2.weight(.bold))
                                                    .foregroundStyle(ThemeColors.urgencyWarning)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 1.5)
                                                    .background(Capsule().fill(ThemeColors.urgencyWarningBg))
                                            }
                                        }
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        if let amount = candidate.amount {
                                            Text(CurrencyFormatting.format(amount, currencyCode: candidate.currencyCode, locale: locale))
                                                .kansoRowPriceStyle()
                                                .foregroundStyle(ThemeColors.textPrimary)
                                        }
                                        Text(candidate.billingCycle.shortSuffix)
                                            .font(.caption2)
                                            .foregroundStyle(ThemeColors.textTertiary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                GlassChromeBar {
                    VStack(spacing: 8) {
                        if exceedsFreeSlots, let remaining = remainingFreeSlots {
                            Text("Free plan has \(remaining) active slots remaining. Uncheck items or unlock Pro.")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(ThemeColors.urgencyWarning)
                                .multilineTextAlignment(.center)

                            Button("Unlock Unlimited Imports") {
                                onUpgrade()
                            }
                            .buttonStyle(KansoPrimaryButtonStyle(backgroundColor: ThemeColors.proGold))
                        } else {
                            Button("Import \(selectedCandidates.count) Subscriptions") {
                                onImport(selectedCandidates)
                            }
                            .buttonStyle(KansoPrimaryButtonStyle())
                            .disabled(selectedCandidates.isEmpty)
                        }
                    }
                }
            }
            .navigationTitle("Bulk Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Safe Camera Image Picker

private struct CameraImagePicker: UIViewControllerRepresentable {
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
        let parent: CameraImagePicker

        init(parent: CameraImagePicker) {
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
