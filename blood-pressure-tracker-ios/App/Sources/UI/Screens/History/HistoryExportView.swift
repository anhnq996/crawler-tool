import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Tab 3: History & Doctor Report — 1-tap Doctor PDF Report preview & ShareSheet,
/// AHA category filters, note/medication search, CSV & JSON backup/restore, and reading detail/edit/delete.
struct HistoryExportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BPStoreManager.self) private var storeManager

    @Query(sort: \BPProfile.createdAt, order: .forward) private var profiles: [BPProfile]
    @Query(sort: \BPReading.measuredAt, order: .reverse) private var allReadings: [BPReading]

    @State private var selectedCategory: BPCategory? = nil
    @State private var searchText: String = ""
    @State private var pdfPreviewFile: ShareableFileItem? = nil
    @State private var exportedShareFile: ShareableFileItem? = nil
    @State private var showJSONImporter = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var activeProfile: BPProfile? {
        ActiveProfileResolver.resolve(profiles: profiles, preferences: preferences)
    }

    private var profileReadings: [BPReading] {
        guard let activeProfile else { return allReadings }
        return allReadings.filter { $0.profileID == activeProfile.id }
    }

    private var accessibleReadings: [BPReading] {
        BPAnalytics.accessibleReadings(
            from: profileReadings,
            isPro: storeManager.isPro,
            referenceDate: Date(),
            calendar: .current
        )
    }

    private var hiddenCount: Int {
        BPAnalytics.hiddenHistoryCount(
            from: profileReadings,
            isPro: storeManager.isPro,
            referenceDate: Date(),
            calendar: .current
        )
    }

    private var filteredReadings: [BPReading] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return accessibleReadings.filter { reading in
            if let selectedCategory, reading.category != selectedCategory {
                return false
            }
            guard !query.isEmpty else { return true }
            return reading.notes.lowercased().contains(query)
                || reading.medicationNote.lowercased().contains(query)
                || reading.formattedReading.contains(query)
                || L10n.tr(reading.category.localizedTitleKey, locale: locale).lowercased().contains(query)
        }
    }

    private var groupedByDay: [(day: Date, readings: [BPReading])] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: filteredReadings) { reading in
            cal.startOfDay(for: reading.measuredAt)
        }
        return grouped.keys.sorted(by: >).map { day in
            (day: day, readings: (grouped[day] ?? []).sorted { $0.measuredAt > $1.measuredAt })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                // 1-Tap Doctor PDF Report Banner
                Section {
                    doctorPDFHeroCard
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                // Category Filter Strip
                Section {
                    categoryFilterBar
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                // Hidden Free-Tier Older Readings Notice
                if hiddenCount > 0 {
                    Section {
                        olderHistoryLockedCard
                            .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 6, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }

                // Grouped Chronological Readings
                if groupedByDay.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "list.bullet.clipboard")
                                .font(.largeTitle)
                                .foregroundStyle(ThemeColors.textTertiary)
                            Text(L10n.tr("No readings recorded for this period.", locale: locale))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(ThemeColors.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                } else {
                    ForEach(groupedByDay, id: \.day) { section in
                        Section {
                            ForEach(section.readings) { reading in
                                Button {
                                    HapticEngine.selection()
                                    router.presentReadingDetail(reading.id)
                                } label: {
                                    BPReadingCompactRow(reading: reading)
                                }
                                .buttonStyle(.plain)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(ThemeColors.bgElevated)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteReading(reading)
                                    } label: {
                                        Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                    }

                                    Button {
                                        router.presentEditReading(reading.id)
                                    } label: {
                                        Label(L10n.tr("Edit", locale: locale), systemImage: "pencil")
                                    }
                                    .tint(ThemeColors.brandPrimary)
                                }
                            }
                        } header: {
                            Text(BPFormatting.formatShortDate(section.day, locale: locale))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: Text(L10n.tr("Search notes or medication", locale: locale))
            )
            .navigationTitle(L10n.tr("History", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherToolbarMenu(profiles: profiles, activeProfile: activeProfile)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            handleExportDoctorPDF()
                        } label: {
                            Label(
                                storeManager.canExportDoctorPDF()
                                    ? L10n.tr("Export Doctor PDF", locale: locale)
                                    : "\(L10n.tr("Export Doctor PDF", locale: locale)) (\(L10n.tr("Pro", locale: locale)))",
                                systemImage: "doc.richtext.fill"
                            )
                        }

                        Button {
                            exportCSV()
                        } label: {
                            Label(L10n.tr("Export CSV", locale: locale), systemImage: "doc.plaintext")
                        }

                        Divider()

                        Button {
                            if storeManager.canUseFullHistoryExport() {
                                exportJSON()
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            Label(
                                storeManager.canUseFullHistoryExport()
                                    ? L10n.tr("Export JSON Backup", locale: locale)
                                    : "\(L10n.tr("Export JSON Backup", locale: locale)) (\(L10n.tr("Pro", locale: locale)))",
                                systemImage: "arrow.up.doc"
                            )
                        }

                        Button {
                            if storeManager.canUseFullHistoryExport() {
                                showJSONImporter = true
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            Label(
                                storeManager.canUseFullHistoryExport()
                                    ? L10n.tr("Restore JSON Backup", locale: locale)
                                    : "\(L10n.tr("Restore JSON Backup", locale: locale)) (\(L10n.tr("Pro", locale: locale)))",
                                systemImage: "arrow.down.doc"
                            )
                        }
                    } label: {
                        Label(L10n.tr("Export", locale: locale), systemImage: "square.and.arrow.up")
                    }
                }
            }
            .sheet(item: $pdfPreviewFile) { file in
                let targetReadings = filteredReadings.isEmpty ? accessibleReadings : filteredReadings
                let categoryLabel = (selectedCategory != nil && !filteredReadings.isEmpty)
                    ? L10n.tr(selectedCategory!.localizedShortTitleKey, locale: locale)
                    : nil
                DoctorPDFPreviewSheet(
                    fileURL: file.url,
                    readings: targetReadings,
                    profileName: activeProfile?.displayTitle ?? L10n.tr("Me", locale: locale),
                    targetSystolic: activeProfile?.targetSystolic ?? 120,
                    targetDiastolic: activeProfile?.targetDiastolic ?? 80,
                    isPro: storeManager.isPro,
                    initialRange: .allTime,
                    categoryFilterLabel: categoryLabel
                )
                .environment(\.locale, locale)
            }
            .sheet(item: $exportedShareFile) { file in
                ActivityShareSheet(items: [file.url])
            }
            .fileImporter(
                isPresented: $showJSONImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleJSONImport(result)
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    // MARK: - Doctor PDF Hero Card

    private var doctorPDFHeroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.brandTint)
                        .frame(width: 44, height: 44)
                    Image(systemName: "doc.richtext.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(L10n.tr("Doctor PDF Report", locale: locale))
                            .font(PulseTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if !storeManager.isPro {
                            Text(L10n.tr("Pro", locale: locale))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(ThemeColors.proGold)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(ThemeColors.proGoldBg))
                        }
                    }
                    Text(L10n.tr("Generate a clean, printable multi-page report with averages, AHA breakdown, and full log.", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                HapticEngine.impact(.light)
                handleExportDoctorPDF()
            } label: {
                Label(L10n.tr("Export Doctor PDF", locale: locale), systemImage: "doc.text.magnifyingglass")
            }
            .buttonStyle(PulsePrimaryButtonStyle())
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Category Filter Chips

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    title: L10n.tr("All", locale: locale),
                    isSelected: selectedCategory == nil,
                    tint: ThemeColors.brandPrimary
                ) {
                    selectedCategory = nil
                }

                ForEach(BPCategory.allCases) { category in
                    filterChip(
                        title: L10n.tr(category.localizedShortTitleKey, locale: locale),
                        isSelected: selectedCategory == category,
                        tint: ThemeColors.foreground(for: category)
                    ) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func filterChip(
        title: String,
        isSelected: Bool,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? tint : ThemeColors.bgElevated)
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(isSelected ? tint : ThemeColors.hairlineBorder, lineWidth: 1)
                        )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Free-Tier Older History Banner

    private var olderHistoryLockedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.headline)
                    .foregroundStyle(ThemeColors.proGold)
                Text(L10n.tr("%lld older readings stored safely on your device. Upgrade to Pro to view & export all history.", locale: locale, arguments: [Int64(hiddenCount)]))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ThemeColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                HapticEngine.selection()
                router.showPaywall = true
            } label: {
                Text(L10n.tr("Unlock Full History", locale: locale))
            }
            .buttonStyle(PulseSecondaryButtonStyle(tint: ThemeColors.proGold, background: ThemeColors.proGoldBg))
        }
        .pulseCard(padding: 14, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Actions (PDF, CSV, JSON, Delete)

    private func handleExportDoctorPDF() {
        guard storeManager.canExportDoctorPDF() else {
            router.showPaywall = true
            return
        }
        let targetReadings = filteredReadings.isEmpty ? accessibleReadings : filteredReadings
        let rangeTitle: String
        if let selectedCategory, !filteredReadings.isEmpty {
            rangeTitle = "\(L10n.tr("All Time", locale: locale)) · \(L10n.tr(selectedCategory.localizedShortTitleKey, locale: locale))"
        } else {
            rangeTitle = L10n.tr("All Time", locale: locale)
        }
        do {
            let url = try BPExportService.writeDoctorPDFFile(
                readings: targetReadings,
                profileName: activeProfile?.displayTitle ?? L10n.tr("Me", locale: locale),
                rangeTitle: rangeTitle,
                targetSystolic: activeProfile?.targetSystolic ?? 120,
                targetDiastolic: activeProfile?.targetDiastolic ?? 80,
                locale: locale
            )
            HapticEngine.success()
            pdfPreviewFile = ShareableFileItem(url: url)
        } catch {
            presentAlert(title: L10n.tr("Doctor PDF Report", locale: locale), message: error.localizedDescription)
        }
    }

    private func exportCSV() {
        guard !accessibleReadings.isEmpty else {
            presentAlert(
                title: L10n.tr("Export CSV", locale: locale),
                message: L10n.tr("There are no readings available to export.", locale: locale)
            )
            return
        }
        do {
            let url = try BPExportService.writeCSVFile(
                readings: accessibleReadings,
                profiles: profiles,
                locale: locale
            )
            HapticEngine.success()
            exportedShareFile = ShareableFileItem(url: url)
        } catch {
            presentAlert(title: L10n.tr("Export CSV", locale: locale), message: error.localizedDescription)
        }
    }

    private func exportJSON() {
        do {
            let url = try BPExportService.writeJSONFile(profiles: profiles, readings: allReadings)
            HapticEngine.success()
            exportedShareFile = ShareableFileItem(url: url)
        } catch {
            presentAlert(title: L10n.tr("Export JSON Backup", locale: locale), message: error.localizedDescription)
        }
    }

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            presentAlert(title: L10n.tr("Restore JSON Backup", locale: locale), message: error.localizedDescription)
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try BPExportService.decodeJSONBackup(data)
                let importedCount = BPBackupRestoreHelper.restore(
                    decoded: decoded,
                    into: modelContext,
                    preferences: preferences,
                    locale: locale
                )
                BPSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
                HapticEngine.success()

                if importedCount == 0 && !decoded.readings.isEmpty {
                    presentAlert(
                        title: L10n.tr("Backup Restored", locale: locale),
                        message: L10n.tr("All readings in this backup are already present on your device.", locale: locale)
                    )
                } else {
                    presentAlert(
                        title: L10n.tr("Backup Restored", locale: locale),
                        message: L10n.tr("Imported %lld new readings.", locale: locale, arguments: [Int64(importedCount)])
                    )
                }
            } catch {
                presentAlert(
                    title: L10n.tr("Restore JSON Backup", locale: locale),
                    message: error.localizedDescription
                )
            }
        }
    }

    private func deleteReading(_ reading: BPReading) {
        modelContext.delete(reading)
        try? modelContext.save()
        BPSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
        HapticEngine.success()
    }

    private func presentAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }
}

// MARK: - Reading Detail Sheet

struct ReadingDetailSheetView: View {
    let reading: BPReading
    let onEdit: () -> Void
    let onDeleted: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale

    @State private var showDeleteConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Hero Vitals Card
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            BPCategoryBadge(category: reading.category)
                            if reading.isLowBloodPressure {
                                LowBPBadge()
                            }
                            Spacer()
                        }

                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(reading.formattedReading)
                                .pulseHeroReadingStyle()
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(L10n.tr("mmHg", locale: locale))
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textTertiary)
                        }

                        HStack(spacing: 16) {
                            metricPill(
                                title: L10n.tr("Pulse", locale: locale),
                                value: BPFormatting.formatPulse(reading.pulse, locale: locale)
                            )
                            metricPill(
                                title: L10n.tr("PP", locale: locale),
                                value: "\(reading.pulsePressure) \(L10n.tr("mmHg", locale: locale))"
                            )
                            metricPill(
                                title: L10n.tr("MAP", locale: locale),
                                value: "\(BPFormatting.formatDecimal(reading.meanArterialPressure, fractionDigits: 1, locale: locale))"
                            )
                        }

                        Divider().overlay(ThemeColors.hairlineBorder)

                        Text(L10n.tr(reading.category.localizedGuidanceKey, locale: locale))
                            .font(.subheadline)
                            .foregroundStyle(reading.category.isCrisis ? ThemeColors.bpCrisis : ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .pulseCard(padding: 18, cornerRadius: 20)

                    // Metadata Card
                    VStack(alignment: .leading, spacing: 12) {
                        detailRow(
                            label: L10n.tr("Measured At", locale: locale),
                            value: BPFormatting.formatDateTime(reading.measuredAt, locale: locale)
                        )
                        Divider().overlay(ThemeColors.hairlineBorder)
                        detailRow(
                            label: L10n.tr("Arm", locale: locale),
                            value: L10n.tr(reading.arm.localizedTitleKey, locale: locale)
                        )
                        Divider().overlay(ThemeColors.hairlineBorder)
                        detailRow(
                            label: L10n.tr("Posture", locale: locale),
                            value: L10n.tr(reading.posture.localizedTitleKey, locale: locale)
                        )
                    }
                    .pulseCard(padding: 16, cornerRadius: 18)

                    // Tags
                    if !reading.tags.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.tr("Tags", locale: locale))
                                .font(PulseTypography.cardTitle)
                                .foregroundStyle(ThemeColors.textPrimary)

                            TagFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                                ForEach(reading.tags) { tag in
                                    HStack(spacing: 5) {
                                        Image(systemName: tag.sfSymbol)
                                            .font(.caption2.weight(.semibold))
                                        Text(L10n.tr(tag.localizedTitleKey, locale: locale))
                                            .font(.caption.weight(.semibold))
                                    }
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(ThemeColors.brandTint))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .pulseCard(padding: 16, cornerRadius: 18)
                    }

                    // Medication & Notes
                    if !reading.medicationNote.isEmpty || !reading.notes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            if !reading.medicationNote.isEmpty {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(L10n.tr("Medication", locale: locale))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(ThemeColors.textSecondary)
                                    Text(reading.medicationNote)
                                        .font(.body)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                }
                            }
                            if !reading.medicationNote.isEmpty && !reading.notes.isEmpty {
                                Divider().overlay(ThemeColors.hairlineBorder)
                            }
                            if !reading.notes.isEmpty {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(L10n.tr("Notes", locale: locale))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(ThemeColors.textSecondary)
                                    Text(reading.notes)
                                        .font(.body)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .pulseCard(padding: 16, cornerRadius: 18)
                    }

                    Button(role: .destructive) {
                        HapticEngine.warning()
                        showDeleteConfirm = true
                    } label: {
                        Label(L10n.tr("Delete Reading", locale: locale), systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(ThemeColors.bpStage2Bg)
                            )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Details", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Edit", locale: locale)) {
                        onEdit()
                    }
                    .fontWeight(.semibold)
                }
            }
            .confirmationDialog(
                L10n.tr("Delete Reading?", locale: locale),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    modelContext.delete(reading)
                    try? modelContext.save()
                    HapticEngine.success()
                    onDeleted()
                    dismiss()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This reading will be permanently removed from this device.", locale: locale))
            }
        }
    }

    private func metricPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColors.textTertiary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(ThemeColors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ThemeColors.textPrimary)
        }
    }
}
