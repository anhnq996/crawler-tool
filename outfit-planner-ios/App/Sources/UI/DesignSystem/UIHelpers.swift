import Observation
import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Safe In-App Safari Sheet

struct SafariView: UIViewControllerRepresentable {
    let url: URL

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
        vc.preferredControlTintColor = UIColor(hex: "#9A4D32")
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

// MARK: - Activity Share Sheet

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

// MARK: - Camera Image Picker

struct CameraImagePicker: UIViewControllerRepresentable {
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

// MARK: - Fresh SwiftData Sync Service (WidgetSnapshot + Notifications + Auto Snapshot)

@MainActor
enum ClosetSyncService {
    private static var pendingNotificationTask: Task<Void, Never>?

    /// Always fetches fresh records directly from `ModelContext` (never trusts potentially stale `@Query` arrays),
    /// updates `WidgetSnapshot` + WidgetKit timelines, cancels any overlapping reminder reschedule task,
    /// and optionally writes a rotating automatic local JSON recovery snapshot.
    static func syncAll(
        modelContext: ModelContext,
        preferences: AppPreferences,
        isPro: Bool,
        saveAutoSnapshot: Bool = false
    ) {
        let now = Date()
        let freshItems = (try? modelContext.fetch(
            FetchDescriptor<ClothingItem>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        )) ?? []
        let freshOutfits = (try? modelContext.fetch(
            FetchDescriptor<OutfitCombination>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        )) ?? []
        let freshLogs = (try? modelContext.fetch(
            FetchDescriptor<OutfitLogEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        )) ?? []
        let freshPackingLists = (try? modelContext.fetch(
            FetchDescriptor<PackingList>(sortBy: [SortDescriptor(\.startDate, order: .reverse)])
        )) ?? []

        let itemsByID = Dictionary(freshItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let outfitsByID = Dictionary(freshOutfits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let todayKey = OutfitLogEntry.dayKey(for: now)

        let todayLogs = freshLogs
            .filter { $0.dayKey == todayKey }
            .sorted { $0.timeSlot.sortOrder < $1.timeSlot.sortOrder }

        let plannedOutfits: [WidgetPlannedOutfit] = todayLogs.map { log in
            let linkedOutfit = log.outfitID.flatMap { outfitsByID[$0] }
            let resolvedGarments = log.itemIDs.compactMap { itemsByID[$0] }
            let thumbs: [WidgetGarmentThumb] = resolvedGarments.prefix(4).map { item in
                WidgetGarmentThumb(
                    id: item.id,
                    name: item.name,
                    categoryRaw: item.categoryRaw,
                    colorHex: item.colorHex,
                    symbolName: item.symbolName,
                    thumbnailFilename: item.thumbnailFilename ?? item.imageFilename
                )
            }
            let title = !log.outfitNameSnapshot.isEmpty
                ? log.outfitNameSnapshot
                : (linkedOutfit?.name ?? L10n.tr("Today's Look", locale: preferences.effectiveLocale))

            return WidgetPlannedOutfit(
                id: log.id,
                outfitID: log.outfitID,
                outfitName: title,
                timeSlotRaw: log.timeSlotRaw,
                occasionRaw: linkedOutfit?.occasionRaw ?? Occasion.casual.rawValue,
                itemCount: max(resolvedGarments.count, log.itemIDs.count),
                garments: thumbs
            )
        }

        let suggestedName: String?
        if let firstPlanned = plannedOutfits.first {
            suggestedName = firstPlanned.outfitName
        } else if let favOutfit = freshOutfits.first(where: \.isFavorite) ?? freshOutfits.first {
            suggestedName = favOutfit.name
        } else if !freshItems.isEmpty {
            let suggestion = OutfitSuggestionEngine.suggestSingle(
                from: freshItems,
                request: OutfitSuggestionRequest(
                    season: Season.current(for: now),
                    occasion: .casual,
                    includeAccessories: preferences.defaultIncludeAccessories
                ),
                referenceDate: now
            )
            suggestedName = suggestion?.suggestedName
        } else {
            suggestedName = nil
        }

        let snapshot = WidgetSnapshot(
            updatedAt: now,
            isPro: isPro,
            totalItemsCount: freshItems.count,
            totalOutfitsCount: freshOutfits.count,
            laundryItemsCount: freshItems.filter(\.isInLaundry).count,
            wornTodayCount: todayLogs.count,
            unwornItemsCount: freshItems.filter { $0.wearCount == 0 }.count,
            todayOutfits: plannedOutfits,
            suggestedOutfitName: suggestedName
        )

        WidgetSnapshotStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        // Reschedule or cancel morning outfit reminder without overlapping task races
        let reminderEnabled = preferences.morningReminderEnabled
        let hour = preferences.reminderHour
        let minute = preferences.reminderMinute
        let activeLocale = preferences.effectiveLocale
        let plannedTitleForAlert = plannedOutfits.first?.outfitName

        pendingNotificationTask?.cancel()
        pendingNotificationTask = Task {
            guard !Task.isCancelled else { return }
            if reminderEnabled {
                _ = await ClosetNotificationScheduler.shared.scheduleMorningReminder(
                    hour: hour,
                    minute: minute,
                    plannedOutfitName: plannedTitleForAlert,
                    locale: activeLocale
                )
            } else {
                ClosetNotificationScheduler.shared.cancelMorningReminder()
            }
        }

        // Persist automatic local recovery snapshot on meaningful mutations
        if saveAutoSnapshot && (!freshItems.isEmpty || !freshOutfits.isEmpty) {
            let saved = ClosetBackupService.saveAutomaticLocalSnapshot(
                items: freshItems,
                outfits: freshOutfits,
                logs: freshLogs,
                packingLists: freshPackingLists,
                currencyCode: preferences.currencyCode
            )
            if saved {
                preferences.lastAutoSnapshotDate = now
            }
        }
    }
}

// MARK: - App Navigation Router

@MainActor
@Observable
final class AppRouter {
    enum Tab: String, Hashable, CaseIterable {
        case closet
        case outfits
        case plan
        case insights
    }

    enum PlanSegment: String, Hashable, CaseIterable {
        case calendar
        case packing
    }

    enum StudioMode: String, Hashable, CaseIterable {
        case gallery
        case suggester
    }

    enum ActiveSheet: Identifiable, Hashable {
        case addGarment
        case editGarment(UUID)
        case editOutfit(UUID?)
        case paywall
        case settings

        var id: String {
            switch self {
            case .addGarment: return "addGarment"
            case .editGarment(let id): return "editGarment_\(id.uuidString)"
            case .editOutfit(let id): return "editOutfit_\(id?.uuidString ?? "new")"
            case .paywall: return "paywall"
            case .settings: return "settings"
            }
        }
    }

    var selectedTab: Tab = .closet
    var planSegment: PlanSegment = .calendar
    var studioMode: StudioMode = .gallery
    var activeSheet: ActiveSheet? = nil
    var pinnedSuggesterItemID: UUID? = nil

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

    var showSettings: Bool {
        get {
            if case .settings = activeSheet { return true }
            return false
        }
        set {
            if newValue {
                activeSheet = .settings
            } else if case .settings = activeSheet {
                activeSheet = nil
            }
        }
    }

    init(initialTab: Tab = .closet) {
        self.selectedTab = initialTab
    }

    func openSuggester(pinning itemID: UUID) {
        pinnedSuggesterItemID = itemID
        studioMode = .suggester
        selectedTab = .outfits
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = url.host?.lowercased() ?? ""
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "today":
            selectedTab = .plan
            planSegment = .calendar
        case "closet":
            selectedTab = .closet
        case "add-garment":
            selectedTab = .closet
            activeSheet = .addGarment
        case "studio":
            selectedTab = .outfits
            studioMode = .suggester
        case "packing":
            selectedTab = .plan
            planSegment = .packing
        case "paywall":
            activeSheet = .paywall
        case "outfit":
            if let idStr = pathComponents.first, let uuid = UUID(uuidString: idStr) {
                selectedTab = .outfits
                activeSheet = .editOutfit(uuid)
            } else {
                selectedTab = .outfits
            }
        case "garment":
            if let idStr = pathComponents.first, let uuid = UUID(uuidString: idStr) {
                selectedTab = .closet
                activeSheet = .editGarment(uuid)
            } else {
                selectedTab = .closet
            }
        default:
            break
        }
    }
}
