import SwiftData
import SwiftUI

/// Tab 2: Visual monthly billing calendar with color-coded renewal/trial dots,
/// month spend summary, and selected-day / chronological upcoming agenda.
struct RenewalCalendarView: View {
    struct CalendarOccurrence: Identifiable {
        let id: String
        let item: SubscriptionItem
        let date: Date
        let isTrialDeadline: Bool
    }

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    @State private var displayedMonth: Date = Calendar.current.startOfMonth(for: Date())
    @State private var selectedDate: Date? = nil

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.locale = locale
        return cal
    }

    private var activeAndTrialItems: [SubscriptionItem] {
        allItems.filter { $0.status == .active || $0.status == .trial }
    }

    private var monthOccurrences: [CalendarOccurrence] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth) else {
            return []
        }

        var results: [CalendarOccurrence] = []

        for item in activeAndTrialItems {
            if item.status == .trial {
                let d = item.cancelDeadlineDate
                if d >= monthInterval.start && d < monthInterval.end {
                    results.append(CalendarOccurrence(
                        id: "\(item.id.uuidString)_trial_\(d.timeIntervalSince1970)",
                        item: item,
                        date: d,
                        isTrialDeadline: true
                    ))
                }
            } else {
                // Project recurring billing dates across the displayed month
                var cursor = item.nextRenewalDate
                // Step back if displayedMonth is earlier than cursor (up to 24 steps)
                var guardCount = 0
                while cursor >= monthInterval.end && guardCount < 24 {
                    cursor = previousDate(from: cursor, cycle: item.billingCycle)
                    guardCount += 1
                }
                guardCount = 0
                while cursor < monthInterval.start && guardCount < 60 {
                    cursor = item.billingCycle.nextDate(from: cursor, calendar: calendar)
                    guardCount += 1
                }
                var safety = 0
                let earliestStart = calendar.startOfDay(for: item.startDate)
                while cursor >= monthInterval.start && cursor < monthInterval.end && safety < 10 {
                    if cursor >= earliestStart {
                        results.append(CalendarOccurrence(
                            id: "\(item.id.uuidString)_\(cursor.timeIntervalSince1970)",
                            item: item,
                            date: cursor,
                            isTrialDeadline: false
                        ))
                    }
                    cursor = item.billingCycle.nextDate(from: cursor, calendar: calendar)
                    safety += 1
                }
            }
        }

        return results.sorted { $0.date < $1.date }
    }

    private var occurrencesByDay: [Int: [CalendarOccurrence]] {
        Dictionary(grouping: monthOccurrences) { occ in
            calendar.component(.day, from: occ.date)
        }
    }

    private var monthTotalBase: Decimal {
        monthOccurrences
            .filter { !$0.isTrialDeadline }
            .reduce(Decimal(0)) { partial, occ in
                partial + CurrencyConverter.shared.convert(
                    occ.item.amount,
                    from: occ.item.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
            }
    }

    private var remainingMonthBase: Decimal {
        let startOfToday = calendar.startOfDay(for: Date())
        return monthOccurrences
            .filter { !$0.isTrialDeadline && $0.date >= startOfToday }
            .reduce(Decimal(0)) { partial, occ in
                partial + CurrencyConverter.shared.convert(
                    occ.item.amount,
                    from: occ.item.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
            }
    }

    private var trialDeadlinesInMonth: Int {
        monthOccurrences.filter(\.isTrialDeadline).count
    }

    private var displayedOccurrences: [CalendarOccurrence] {
        guard let selectedDate else { return monthOccurrences }
        return monthOccurrences.filter { calendar.isDate($0.date, inSameDayAs: selectedDate) }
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
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    monthSummaryCard
                    calendarGridCard
                    agendaSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .adaptiveReadableWidth()
            }
            .scrollIndicators(.hidden)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month) || selectedDate != nil {
                        Button("Today") {
                            HapticEngine.selection()
                            if reduceMotion {
                                displayedMonth = calendar.startOfMonth(for: Date())
                                selectedDate = nil
                            } else {
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                    displayedMonth = calendar.startOfMonth(for: Date())
                                    selectedDate = nil
                                }
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        router.quickAddInitialMode = .catalog
                        router.showQuickAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    .accessibilityLabel("Add Subscription")
                }
            }
        }
    }

    // MARK: - Month Summary Card

    private var monthSummaryCard: some View {
        VStack(spacing: 14) {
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
                .accessibilityLabel("Previous month")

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
                .accessibilityLabel("Next month")
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Due This Month")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(CurrencyFormatting.format(monthTotalBase, currencyCode: preferences.baseCurrencyCode, locale: locale))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Remaining")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(CurrencyFormatting.format(remainingMonthBase, currencyCode: preferences.baseCurrencyCode, locale: locale))
                        .font(.system(.headline, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                if trialDeadlinesInMonth > 0 {
                    Divider().frame(height: 28)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Trials")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        Text("\(trialDeadlinesInMonth)")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.urgencyWarning)
                    }
                }
            }

            Text("Actual charges scheduled this month (includes annual bills)")
                .font(.caption2)
                .foregroundStyle(ThemeColors.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .subWardCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - 7-Column Calendar Grid

    private var calendarGridCard: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return VStack(spacing: 10) {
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

            Divider().overlay(ThemeColors.hairlineBorder)

            HStack(spacing: 14) {
                legendDot(color: ThemeColors.urgencyCritical, label: L10n.tr("Trial", locale: locale))
                legendDot(color: ThemeColors.brandPrimary, label: L10n.tr("Renewal", locale: locale))
                legendDot(color: ThemeColors.urgencySafe, label: L10n.tr("Canceled", locale: locale))
                Spacer(minLength: 0)
            }
        }
        .subWardCard(padding: 14, cornerRadius: 18)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    private func dayCell(for date: Date) -> some View {
        let dayNum = calendar.component(.day, from: date)
        let occs = occurrencesByDay[dayNum] ?? []
        let isToday = calendar.isDateInToday(date)
        let isSelected = selectedDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
        let hasTrial = occs.contains(where: \.isTrialDeadline)

        return Button {
            HapticEngine.selection()
            if reduceMotion {
                if isSelected {
                    selectedDate = nil
                } else {
                    selectedDate = date
                }
            } else {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    if isSelected {
                        selectedDate = nil
                    } else {
                        selectedDate = date
                    }
                }
            }
        } label: {
            VStack(spacing: 4) {
                Text("\(dayNum)")
                    .font(.subheadline.weight(isToday || isSelected ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                        isSelected ? .white : (isToday ? ThemeColors.brandPrimary : ThemeColors.textPrimary)
                    )

                HStack(spacing: 3) {
                    ForEach(Array(occs.prefix(3).enumerated()), id: \.offset) { _, occ in
                        Circle()
                            .fill(
                                isSelected
                                    ? Color.white
                                    : (occ.isTrialDeadline ? ThemeColors.urgencyCritical : Color(hex: occ.item.brandColorHex))
                            )
                            .frame(width: 5, height: 5)
                    }
                    if occs.count > 3 {
                        Text("+")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isSelected ? .white : ThemeColors.textTertiary)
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
                            ? ThemeColors.brandPrimary
                            : (hasTrial ? ThemeColors.urgencyWarningBg : (isToday ? ThemeColors.brandTint : Color.clear))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                isToday && !isSelected ? ThemeColors.brandPrimary.opacity(0.45) : Color.clear,
                                lineWidth: 1.2
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Agenda Timeline

    private var agendaSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if let selected = selectedDate {
                    Text(selected.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale)))
                        .font(SubWardTypography.sectionTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Button("Show all month") {
                        HapticEngine.selection()
                        self.selectedDate = nil
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                } else {
                    Text("Renewals & Trial Deadlines")
                        .font(SubWardTypography.sectionTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text("\(monthOccurrences.count)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }

            if displayedOccurrences.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.urgencySafe)
                    Text(selectedDate != nil ? "No bills on this day" : "No bills scheduled this month")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text("Enjoy a charge-free day.")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .subWardCard(padding: 24, cornerRadius: 16)
            } else {
                VStack(spacing: 10) {
                    ForEach(displayedOccurrences) { occ in
                        NavigationLink {
                            SubscriptionDetailView(item: occ.item)
                        } label: {
                            HStack(spacing: 12) {
                                // Date pillar
                                VStack(spacing: 1) {
                                    Text(occ.date.formatted(.dateTime.month(.abbreviated).locale(locale)).uppercased())
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(occ.isTrialDeadline ? ThemeColors.urgencyCritical : ThemeColors.textTertiary)
                                    Text(occ.date.formatted(.dateTime.day().locale(locale)))
                                        .font(.system(.headline, design: .rounded).weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(ThemeColors.textPrimary)
                                }
                                .frame(width: 40)

                                ServiceBrandAvatar(
                                    brandColorHex: occ.item.brandColorHex,
                                    iconSymbol: occ.item.iconSymbol,
                                    monogram: occ.item.monogram,
                                    size: 40
                                )

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(occ.item.name)
                                        .font(.headline)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                        .lineLimit(1)

                                    Text(occ.isTrialDeadline ? "Trial cancel deadline" : "Auto-renewal · \(occ.item.billingPlatform.displayName)")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(occ.isTrialDeadline ? ThemeColors.urgencyCritical : ThemeColors.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 6)

                                Text(CurrencyFormatting.format(occ.item.amount, currencyCode: occ.item.currencyCode, locale: locale))
                                    .subWardRowPriceStyle()
                                    .foregroundStyle(ThemeColors.textPrimary)
                            }
                            .subWardCard(padding: 13, cornerRadius: 16)
                        }
                        .buttonStyle(SubWardCardPressStyle())
                    }
                }
            }
        }
    }

    private func shiftMonth(by delta: Int) {
        HapticEngine.selection()
        if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            if reduceMotion {
                displayedMonth = calendar.startOfMonth(for: next)
                selectedDate = nil
            } else {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    displayedMonth = calendar.startOfMonth(for: next)
                    selectedDate = nil
                }
            }
        }
    }

    private func previousDate(from date: Date, cycle: BillingCycle) -> Date {
        switch cycle {
        case .weekly:
            return calendar.date(byAdding: .day, value: -7, to: date) ?? date
        case .monthly:
            return calendar.date(byAdding: .month, value: -1, to: date) ?? date
        case .quarterly:
            return calendar.date(byAdding: .month, value: -3, to: date) ?? date
        case .semiAnnual:
            return calendar.date(byAdding: .month, value: -6, to: date) ?? date
        case .yearly:
            return calendar.date(byAdding: .year, value: -1, to: date) ?? date
        }
    }
}

private extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        let components = dateComponents([.year, .month], from: date)
        return self.date(from: components) ?? date
    }
}
