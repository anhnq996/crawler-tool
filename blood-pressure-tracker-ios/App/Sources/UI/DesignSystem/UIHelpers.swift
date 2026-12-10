import Observation
import PDFKit
import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Safe In-App Safari Sheet

struct SafariLinkItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    /// Validates that a user-supplied or constant URL uses strict `http`/`https` with a non-empty host
    /// so `SFSafariViewController` never throws an uncatchable `NSInvalidArgumentException`.
    static func sanitizedWebURL(from rawString: String) -> URL? {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let candidate: String
        if trimmed.contains("://") {
            candidate = trimmed
        } else if trimmed.contains(".") && !trimmed.contains(" ") {
            candidate = "https://\(trimmed)"
        } else {
            return nil
        }

        guard let parsed = URL(string: candidate),
              let scheme = parsed.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = parsed.host, !host.isEmpty else {
            return nil
        }
        return parsed
    }

    private var safeURL: URL {
        if let scheme = url.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           let host = url.host, !host.isEmpty {
            return url
        }
        return AppConstants.privacyPolicyURL
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = false
        let vc = SFSafariViewController(url: safeURL, configuration: config)
        vc.preferredControlTintColor = UIColor(hex: "#1D4ED8")
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

// MARK: - Share Sheet & PDF Document Preview

struct ShareableFileItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.permittedArrowDirections = []
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct PDFDocumentPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = UIColor.secondarySystemBackground
        pdfView.document = PDFDocument(url: url)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        if pdfView.document?.documentURL != url {
            pdfView.document = PDFDocument(url: url)
        }
    }
}

/// Interactive Doctor PDF Report Preview sheet with 1-tap Share / Print action.
struct DoctorPDFPreviewSheet: View {
    let fileURL: URL

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PDFDocumentPreview(url: fileURL)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                GlassChromeBar {
                    Button {
                        HapticEngine.impact(.light)
                        showShareSheet = true
                    } label: {
                        Label(L10n.tr("Export Doctor PDF", locale: locale), systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(PulsePrimaryButtonStyle())
                }
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Doctor PDF Report", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showShareSheet = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel(L10n.tr("Export", locale: locale))
                }
            }
            .sheet(isPresented: $showShareSheet) {
                ActivityShareSheet(items: [fileURL])
            }
        }
    }
}

// MARK: - Fresh-Fetch Sync Coordinator (SwiftData -> WidgetSnapshot + Notifications)

@MainActor
enum BPSyncService {
    private static var pendingRescheduleTask: Task<Void, Never>?

    /// Always fetches fresh `BPProfile` and `BPReading` records directly from `ModelContext`
    /// (never trusting SwiftUI's potentially stale `@Query` after inserts/deletes/imports),
    /// cancels overlapping async reminder reschedule tasks, persists `WidgetSnapshot`,
    /// and reloads WidgetKit timelines.
    static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext
    ) {
        let now = Date()
        let locale = preferences.effectiveLocale

        let profileDescriptor = FetchDescriptor<BPProfile>(
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        let fetchedProfiles = (try? modelContext.fetch(profileDescriptor)) ?? []

        let activeProfile: BPProfile
        if let selectedID = preferences.selectedProfileID,
           let matched = fetchedProfiles.first(where: { $0.id == selectedID }) {
            activeProfile = matched
        } else if let primary = fetchedProfiles.first(where: { $0.isPrimary }) ?? fetchedProfiles.first {
            activeProfile = primary
            if preferences.selectedProfileID != primary.id {
                preferences.selectedProfileID = primary.id
            }
        } else {
            activeProfile = DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
            preferences.selectedProfileID = activeProfile.id
        }

        let readingDescriptor = FetchDescriptor<BPReading>(
            sortBy: [SortDescriptor(\.measuredAt, order: .reverse)]
        )
        let allReadings = (try? modelContext.fetch(readingDescriptor)) ?? []
        let profileReadings = allReadings.filter { $0.profileID == activeProfile.id }

        let snapshot = BPAnalytics.makeWidgetSnapshot(
            readings: profileReadings,
            profileName: activeProfile.displayTitle,
            isPro: isPro,
            referenceDate: now,
            calendar: .current
        )
        WidgetSnapshotStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        let schedule = preferences.reminderSchedule
        pendingRescheduleTask?.cancel()
        pendingRescheduleTask = Task {
            guard !Task.isCancelled else { return }
            _ = await BPNotificationScheduler.shared.reschedule(
                schedule: schedule,
                locale: locale
            )
        }
    }
}

// MARK: - Deduplicated JSON Backup Restore Helper

@MainActor
enum BPBackupRestoreHelper {
    /// Restores a decoded PulseLog JSON backup without creating duplicate primary profiles,
    /// cleans up an untouched empty default primary profile on fresh installs, and selects
    /// the imported profile owning restored readings when the active profile would otherwise be empty.
    @discardableResult
    static func restore(
        decoded: DecodedBPBackup,
        into modelContext: ModelContext,
        preferences: AppPreferences,
        locale: Locale
    ) -> Int {
        let existingProfiles = (try? modelContext.fetch(
            FetchDescriptor<BPProfile>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
        )) ?? []
        let existingReadings = (try? modelContext.fetch(FetchDescriptor<BPReading>())) ?? []

        let existingPrimary = existingProfiles.first(where: { $0.isPrimary }) ?? existingProfiles.first
        let existingPrimaryReadingCount = existingPrimary.map { primary in
            existingReadings.filter { $0.profileID == primary.id }.count
        } ?? 0

        let importedPrimaryDTO = decoded.profiles.first(where: { $0.isPrimary })
        let importedPrimaryHasReadings = importedPrimaryDTO.map { dto in
            decoded.readings.contains { $0.profileID == dto.id }
        } ?? false

        var seenProfileIDs = Set(existingProfiles.map(\.id))
        var seenReadingIDs = Set(existingReadings.map(\.id))

        let shouldReplaceEmptyDefaultPrimary: Bool = {
            guard let existingPrimary,
                  let importedPrimaryDTO,
                  existingPrimaryReadingCount == 0,
                  existingPrimary.id != importedPrimaryDTO.id,
                  importedPrimaryHasReadings else {
                return false
            }
            return true
        }()

        var hasPrimaryProfile = existingPrimary != nil && !shouldReplaceEmptyDefaultPrimary

        if shouldReplaceEmptyDefaultPrimary, let existingPrimary {
            seenProfileIDs.remove(existingPrimary.id)
            modelContext.delete(existingPrimary)
        }

        var insertedPrimaryProfileID: UUID? = nil

        for dto in decoded.profiles where !seenProfileIDs.contains(dto.id) {
            seenProfileIDs.insert(dto.id)
            let profile = dto.toBPProfile()
            if profile.isPrimary {
                if hasPrimaryProfile {
                    profile.isPrimary = false
                } else {
                    hasPrimaryProfile = true
                    insertedPrimaryProfileID = profile.id
                }
            }
            modelContext.insert(profile)
        }

        let currentProfiles = (try? modelContext.fetch(
            FetchDescriptor<BPProfile>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
        )) ?? []
        let fallbackProfile = ActiveProfileResolver.resolve(profiles: currentProfiles, preferences: preferences)
            ?? DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
        seenProfileIDs.insert(fallbackProfile.id)

        var importedCount = 0
        var importedCountsByProfile: [UUID: Int] = [:]

        for dto in decoded.readings where !seenReadingIDs.contains(dto.id) {
            seenReadingIDs.insert(dto.id)
            let reading = dto.toBPReading()
            if !seenProfileIDs.contains(reading.profileID) {
                reading.profileID = fallbackProfile.id
            }
            modelContext.insert(reading)
            importedCount += 1
            importedCountsByProfile[reading.profileID, default: 0] += 1
        }

        try? modelContext.save()

        if shouldReplaceEmptyDefaultPrimary, let insertedPrimaryProfileID {
            preferences.selectedProfileID = insertedPrimaryProfileID
        } else if importedCount > 0 {
            let refreshedReadings = (try? modelContext.fetch(FetchDescriptor<BPReading>())) ?? []
            let activeID = preferences.selectedProfileID
            let activeHasReadings = activeID.map { id in
                seenProfileIDs.contains(id) && refreshedReadings.contains { $0.profileID == id }
            } ?? false

            if !activeHasReadings {
                if let insertedPrimaryProfileID, (importedCountsByProfile[insertedPrimaryProfileID] ?? 0) > 0 {
                    preferences.selectedProfileID = insertedPrimaryProfileID
                } else if let bestProfileID = importedCountsByProfile.max(by: { $0.value < $1.value })?.key {
                    preferences.selectedProfileID = bestProfileID
                }
            }
        }

        return importedCount
    }
}

// MARK: - App Navigation Route State

@MainActor
@Observable
final class AppRouter {
    enum Tab: String, Hashable, CaseIterable {
        case dashboard
        case trends
        case history
        case settings
    }

    enum LogEntryMode: String, Hashable {
        case manual
        case scanner
    }

    enum ActiveSheet: Identifiable, Hashable {
        case log(LogEntryMode)
        case editReading(UUID)
        case readingDetail(UUID)
        case paywall

        var id: String {
            switch self {
            case .log(let mode): return "log_\(mode.rawValue)"
            case .editReading(let id): return "edit_\(id.uuidString)"
            case .readingDetail(let id): return "detail_\(id.uuidString)"
            case .paywall: return "paywall"
            }
        }
    }

    var selectedTab: Tab = .dashboard
    var activeSheet: ActiveSheet? = nil

    var showPaywall: Bool {
        get {
            if case .paywall = activeSheet { return true }
            return false
        }
        set {
            if newValue {
                activeSheet = .paywall
            } else if case .paywall = activeSheet {
                activeSheet = nil
            }
        }
    }

    init(initialTab: Tab = .dashboard) {
        self.selectedTab = initialTab
    }

    func presentLog(mode: LogEntryMode = .manual) {
        activeSheet = .log(mode)
    }

    func presentReadingDetail(_ id: UUID) {
        activeSheet = .readingDetail(id)
    }

    func presentEditReading(_ id: UUID) {
        activeSheet = .editReading(id)
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = url.host?.lowercased() ?? ""
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "log":
            selectedTab = .dashboard
            activeSheet = .log(.manual)
        case "scan", "scanner":
            selectedTab = .dashboard
            activeSheet = .log(.scanner)
        case "trends":
            activeSheet = nil
            selectedTab = .trends
        case "history":
            activeSheet = nil
            selectedTab = .history
        case "paywall":
            activeSheet = .paywall
        case "reading":
            if let idString = pathComponents.first, let uuid = UUID(uuidString: idString) {
                selectedTab = .history
                activeSheet = .readingDetail(uuid)
            }
        default:
            break
        }
    }
}

// MARK: - Profile Avatar & Active Profile Resolution

struct BPProfileAvatar: View {
    let initials: String
    let accentHex: String
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: accentHex))
            Text(initials.prefix(2).uppercased())
                .font(.caption.weight(.bold))
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

@MainActor
enum ActiveProfileResolver {
    static func resolve(
        profiles: [BPProfile],
        preferences: AppPreferences
    ) -> BPProfile? {
        if let selectedID = preferences.selectedProfileID,
           let matched = profiles.first(where: { $0.id == selectedID }) {
            return matched
        }
        return profiles.first(where: { $0.isPrimary }) ?? profiles.first
    }
}

// MARK: - Wrapping Flow Layout for Tag Chips (iOS 16+ Native Layout)

struct TagFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                maxRowWidth = max(maxRowWidth, currentX - horizontalSpacing)
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }

        maxRowWidth = max(maxRowWidth, max(0, currentX - horizontalSpacing))
        return CGSize(width: min(maxWidth, maxRowWidth), height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
