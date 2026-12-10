import SwiftData
import SwiftUI

/// Tab 3: Plan — Segmented switch between Monthly Wear Calendar (supporting multiple outfits per day
/// across Morning / Daytime / Workout / Evening / Special Event slots + 1-tap "Wear Today")
/// and Trip Packing Lists (`TripPackingView`).
struct OutfitCalendarView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]
    @Query(sort: \OutfitLogEntry.date, order: .reverse) private var allLogs: [OutfitLogEntry]

    @State private var displayedMonth: Date = Calendar.current.startOfMonth(for: Date())
    @State private var selectedDate: Date = Date()
    @State private var showLogOutfitSheet = false
    @State private var showNewTripSheet = false
    @State private var toastMessage: String? = nil

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.locale = locale
        return cal
    }

    private var itemsByID: [UUID: ClothingItem] {
        Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var logsByDayKey: [String: [OutfitLogEntry]] {
        Dictionary(grouping: allLogs, by: \.dayKey)
    }

    private var selectedDayKey: String {
        OutfitLogEntry.dayKey(for: selectedDate, calendar: calendar)
    }

    private var selectedDayLogs: [OutfitLogEntry] {
        (logsByDayKey[selectedDayKey] ?? [])
            .sorted { lhs, rhs in
                if lhs.timeSlot.sortOrder != rhs.timeSlot.sortOrder {
                    return lhs.timeSlot.sortOrder < rhs.timeSlot.sortOrder
                }
                return lhs.createdAt < rhs.createdAt
            }
    }

    private var orderedWeekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let firstIndex = max(0, calendar.firstWeekday - 1)
        return Array(symbols[firstIndex...]) + Array(symbols[..<firstIndex])
    }

    private var monthDaysGrid: [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
              let dayRange = calendar.range(of: .day, in: .month, for: displayedMonth) else {
            return []
        }

        let firstWeekdayOfMonth = calendar.component(.weekday, from: monthInterval.start)
        let leadingEmpty = (firstWeekdayOfMonth - calendar.firstWeekday + 7) % 7

        var cells: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for day in dayRange {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: monthInterval.start) {
                cells.append(date)
            }
        }
        return cells
    }

    var body: some View {
        @Bindable var bindableRouter = router

        NavigationStack {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    Picker("", selection: $bindableRouter.planSegment) {
                        Text(L10n.tr("Wear Calendar", locale: locale))
                            .tag(AppRouter.PlanSegment.calendar)
                        Text(L10n.tr("Trip Packing", locale: locale))
                            .tag(AppRouter.PlanSegment.packing)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(ThemeColors.bgPrimary)

                    switch router.planSegment {
                    case .calendar:
                        wearCalendarBody
                    case .packing:
                        TripPackingView(showCreateSheet: $showNewTripSheet)
                    }
                }
                .background(ThemeColors.bgPrimary.ignoresSafeArea())

                if let toastMessage {
                    Text(toastMessage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(ThemeColors.textPrimary.opacity(0.92)))
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle(
                router.planSegment == .calendar
                    ? L10n.tr("Wear Calendar", locale: locale)
                    : L10n.tr("Packing Lists", locale: locale)
            )
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if router.planSegment == .calendar && !calendar.isDateInToday(selectedDate) {
                        Button(L10n.tr("Today", locale: locale)) {
                            HapticEngine.selection()
                            withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84)) {
                                selectedDate = Date()
                                displayedMonth = calendar.startOfMonth(for: Date())
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        if router.planSegment == .calendar {
                            showLogOutfitSheet = true
                        } else if storeManager.isPro {
                            showNewTripSheet = true
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }
                    .accessibilityLabel(
                        router.planSegment == .calendar
                            ? L10n.tr("Log Outfit", locale: locale)
                            : L10n.tr("New Packing List", locale: locale)
                    )
                }
            }
            .sheet(isPresented: $showLogOutfitSheet) {
                LogOutfitSheet(
                    initialDate: selectedDate,
                    allOutfits: allOutfits,
                    allItems: allItems
                ) { entry in
                    saveLogEntry(entry)
                }
                .environment(\.locale, locale)
            }
        }
    }

    // MARK: - Wear Calendar Body

    private var wearCalendarBody: some View {
        ScrollView {
            VStack(spacing: 16) {
                calendarMonthCard
                selectedDayLogsSection

                if !allOutfits.isEmpty {
                    quickWearTodayStrip
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
    }

    private var calendarMonthCard: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return VStack(spacing: 12) {
            // Month navigation header with 44x44pt tap targets
            HStack {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(ThemeColors.bgSubtle))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.tr("Previous month", locale: locale))

                Spacer()

                Text(displayedMonth.formatted(.dateTime.month(.wide).year().locale(locale)))
                    .font(.headline.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Spacer()

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(ThemeColors.bgSubtle))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.tr("Next month", locale: locale))
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(orderedWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ThemeColors.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(monthDaysGrid.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(for: date)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .closetCard(padding: 14, cornerRadius: 18)
    }

    private func dayCell(for date: Date) -> some View {
        let dayNum = calendar.component(.day, from: date)
        let key = OutfitLogEntry.dayKey(for: date, calendar: calendar)
        let dayLogs = logsByDayKey[key] ?? []
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)

        return Button {
            HapticEngine.selection()
            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.84)) {
                selectedDate = date
            }
        } label: {
            VStack(spacing: 4) {
                Text("\(dayNum)")
                    .font(.subheadline.weight(isToday || isSelected ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                        isSelected ? .white : (isToday ? ThemeColors.accentPrimary : ThemeColors.textPrimary)
                    )

                // Up to 3 dots indicating multiple outfits worn on the same day!
                HStack(spacing: 3) {
                    ForEach(0..<min(3, dayLogs.count), id: \.self) { _ in
                        Circle()
                            .fill(isSelected ? Color.white : ThemeColors.accentPrimary)
                            .frame(width: 5, height: 5)
                    }
                    if dayLogs.count > 3 {
                        Text("+")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isSelected ? .white : ThemeColors.accentPrimary)
                    }
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        isSelected
                            ? ThemeColors.accentPrimary
                            : (isToday ? ThemeColors.accentTint : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                isToday && !isSelected ? ThemeColors.accentPrimary.opacity(0.45) : Color.clear,
                                lineWidth: 1.2
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Selected Day Multi-Outfit Log List

    private var selectedDayLogsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selectedDate.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale)))
                        .font(ClosetTypography.sectionTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    if !selectedDayLogs.isEmpty {
                        Text(L10n.tr("%lld wears", locale: locale, arguments: [Int64(selectedDayLogs.count)]))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Spacer()

                Button {
                    HapticEngine.impact(.light)
                    showLogOutfitSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                        Text(
                            selectedDayLogs.isEmpty
                                ? L10n.tr("Log Outfit", locale: locale)
                                : L10n.tr("Log Another Outfit", locale: locale)
                        )
                        .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(ThemeColors.accentPrimary))
                }
                .buttonStyle(.plain)
            }

            if selectedDayLogs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("No Outfits Logged", locale: locale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("Tap Log Outfit to record one or multiple looks for this day.", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .closetCard(padding: 22, cornerRadius: 16, showsShadow: false)
            } else {
                VStack(spacing: 10) {
                    ForEach(selectedDayLogs) { entry in
                        dayLogCard(entry)
                    }
                }
            }
        }
    }

    private func dayLogCard(_ entry: OutfitLogEntry) -> some View {
        let resolvedItems = entry.itemIDs.compactMap { itemsByID[$0] }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: entry.timeSlot.symbolName)
                        .font(.caption2.weight(.bold))
                    Text(entry.timeSlot.localizedTitle(locale: locale))
                        .font(.caption2.weight(.bold))
                }
                .foregroundStyle(ThemeColors.accentPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(ThemeColors.accentTint))

                Text(entry.outfitNameSnapshot.isEmpty ? L10n.tr("Today's Look", locale: locale) : entry.outfitNameSnapshot)
                    .font(.headline)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)

                Spacer()

                Button(role: .destructive) {
                    deleteLogEntry(entry)
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textTertiary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.tr("Delete", locale: locale))
            }

            if !resolvedItems.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(resolvedItems) { item in
                            VStack(spacing: 4) {
                                GarmentImageView(
                                    item: item,
                                    preferThumbnail: true,
                                    contentMode: .fit,
                                    cornerRadius: 10,
                                    showsStageBackground: true
                                )
                                .frame(width: 52, height: 52)

                                Text(item.name)
                                    .font(.caption2)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .lineLimit(1)
                                    .frame(width: 56)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            if !entry.notes.isEmpty {
                Text(entry.notes)
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
        .closetCard(padding: 14, cornerRadius: 16)
    }

    // MARK: - 1-Tap Quick "Wear Today" Strip

    private var quickWearTodayStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("Wear Today", locale: locale))
                .font(ClosetTypography.sectionTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(allOutfits.prefix(6)) { outfit in
                        Button {
                            quickWearOutfitOnSelectedDay(outfit)
                        } label: {
                            HStack(spacing: 10) {
                                OutfitCollagePreviewView(
                                    placements: outfit.placements,
                                    itemsByID: itemsByID,
                                    cornerRadius: 10
                                )
                                .frame(width: 48, height: 48)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(outfit.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(ThemeColors.textPrimary)
                                        .lineLimit(1)
                                    Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(outfit.itemIDs.count)]))
                                        .font(.caption2)
                                        .monospacedDigit()
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }

                                Image(systemName: "plus.circle.fill")
                                    .font(.headline)
                                    .foregroundStyle(ThemeColors.accentPrimary)
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(ThemeColors.bgElevated)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(ClosetCardPressStyle())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Actions

    private func shiftMonth(by delta: Int) {
        HapticEngine.selection()
        if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                displayedMonth = calendar.startOfMonth(for: next)
            }
        }
    }

    private func quickWearOutfitOnSelectedDay(_ outfit: OutfitCombination) {
        let usedSlots = Set(selectedDayLogs.map(\.timeSlot))
        let nextSlot = OutfitTimeSlot.allCases.first { !usedSlots.contains($0) } ?? .day
        let entry = OutfitLogEntry(
            date: selectedDate,
            timeSlot: nextSlot,
            outfitID: outfit.id,
            outfitNameSnapshot: outfit.name,
            itemIDs: outfit.itemIDs,
            calendar: calendar
        )
        saveLogEntry(entry)
    }

    private func saveLogEntry(_ entry: OutfitLogEntry) {
        modelContext.insert(entry)
        WardrobeAnalyticsService.applyLogEntry(entry, to: allItems)
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.success()
        let toast = calendar.isDateInToday(entry.date)
            ? L10n.tr("Logged for Today", locale: locale)
            : L10n.tr("Outfit Saved", locale: locale)
        showToast(toast)
    }

    private func deleteLogEntry(_ entry: OutfitLogEntry) {
        let remaining = allLogs.filter { $0.id != entry.id }
        WardrobeAnalyticsService.revertLogEntry(entry, remainingLogs: remaining, on: allItems)
        modelContext.delete(entry)
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.impact(.medium)
    }

    private func showToast(_ message: String) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) {
            toastMessage = message
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(reduceMotion ? nil : .default) {
                if toastMessage == message {
                    toastMessage = nil
                }
            }
        }
    }
}

// MARK: - Log Outfit Sheet (Supports Saved Outfits OR Direct Garments + Time Slot)

private struct LogOutfitSheet: View {
    private enum Field: Hashable {
        case title
        case notes
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let allOutfits: [OutfitCombination]
    let allItems: [ClothingItem]
    let onSave: (OutfitLogEntry) -> Void

    @State private var date: Date
    @State private var timeSlot: OutfitTimeSlot = .day
    @State private var selectedOutfitID: UUID? = nil
    @State private var customItemIDs: Set<UUID> = []
    @State private var customTitle: String = ""
    @State private var notes: String = ""
    @State private var showCustomItemPicker = false
    @FocusState private var focusedField: Field?

    init(
        initialDate: Date,
        allOutfits: [OutfitCombination],
        allItems: [ClothingItem],
        onSave: @escaping (OutfitLogEntry) -> Void
    ) {
        self._date = State(initialValue: initialDate)
        self.allOutfits = allOutfits
        self.allItems = allItems
        self.onSave = onSave
        self._selectedOutfitID = State(initialValue: allOutfits.first?.id)
    }

    private var selectedOutfit: OutfitCombination? {
        selectedOutfitID.flatMap { id in allOutfits.first { $0.id == id } }
    }

    private var canSave: Bool {
        selectedOutfit != nil || !customItemIDs.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(
                        L10n.tr("Calendar", locale: locale),
                        selection: $date,
                        displayedComponents: [.date]
                    )

                    Picker(L10n.tr("Time Slot", locale: locale), selection: $timeSlot) {
                        ForEach(OutfitTimeSlot.allCases) { slot in
                            Label(slot.localizedTitle(locale: locale), systemImage: slot.symbolName)
                                .tag(slot)
                        }
                    }
                }

                if !allOutfits.isEmpty {
                    Section(L10n.tr("Saved Outfits", locale: locale)) {
                        ForEach(allOutfits) { outfit in
                            let isSelected = selectedOutfitID == outfit.id
                            Button {
                                HapticEngine.selection()
                                selectedOutfitID = outfit.id
                                customItemIDs.removeAll()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(outfit.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(ThemeColors.textPrimary)
                                        Text("\(outfit.occasion.localizedTitle(locale: locale)) · \(L10n.tr("%lld items", locale: locale, arguments: [Int64(outfit.itemIDs.count)]))")
                                            .font(.caption)
                                            .foregroundStyle(ThemeColors.textSecondary)
                                    }
                                    Spacer()
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(ThemeColors.accentPrimary)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section(L10n.tr("Add Pieces", locale: locale)) {
                    Button {
                        HapticEngine.selection()
                        showCustomItemPicker = true
                    } label: {
                        HStack {
                            Label(L10n.tr("Add Pieces", locale: locale), systemImage: "tshirt.fill")
                            Spacer()
                            if !customItemIDs.isEmpty {
                                Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(customItemIDs.count)]))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.accentPrimary)
                            }
                        }
                    }

                    if !customItemIDs.isEmpty {
                        TextField(L10n.tr("Outfit Name", locale: locale), text: $customTitle)
                            .focused($focusedField, equals: .title)
                    }
                }

                Section(L10n.tr("Notes", locale: locale)) {
                    TextField(L10n.tr("Notes", locale: locale), text: $notes, axis: .vertical)
                        .focused($focusedField, equals: .notes)
                        .lineLimit(2...4)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.tr("Log Outfit", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        focusedField = nil
                        commitLog()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showCustomItemPicker) {
                GarmentMultiPickerSheet(
                    allItems: allItems,
                    selectedIDs: customItemIDs
                ) { chosen in
                    if !chosen.isEmpty {
                        selectedOutfitID = nil
                        customItemIDs = Set(chosen.map(\.id))
                    }
                }
                .environment(\.locale, locale)
            }
        }
    }

    private func commitLog() {
        let entry: OutfitLogEntry
        if let outfit = selectedOutfit {
            entry = OutfitLogEntry(
                date: date,
                timeSlot: timeSlot,
                outfitID: outfit.id,
                outfitNameSnapshot: outfit.name,
                itemIDs: outfit.itemIDs,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        } else {
            let trimmedTitle = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let snapshotName = trimmedTitle.isEmpty ? timeSlot.localizedTitle(locale: locale) : trimmedTitle
            entry = OutfitLogEntry(
                date: date,
                timeSlot: timeSlot,
                outfitID: nil,
                outfitNameSnapshot: snapshotName,
                itemIDs: Array(customItemIDs),
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
        onSave(entry)
        dismiss()
    }
}

private extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        let components = dateComponents([.year, .month], from: date)
        return self.date(from: components) ?? date
    }
}
