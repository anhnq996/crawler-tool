import Foundation

public struct WidgetDocumentSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let pageCount: Int
    public let folderName: String
    public let hasOCR: Bool
    public let updatedAt: Date

    public init(
        id: UUID,
        title: String,
        pageCount: Int,
        folderName: String,
        hasOCR: Bool,
        updatedAt: Date
    ) {
        self.id = id
        self.title = title
        self.pageCount = pageCount
        self.folderName = folderName
        self.hasOCR = hasOCR
        self.updatedAt = updatedAt
    }

    public var displaySubtitle: String {
        displaySubtitle(locale: L10n.activeLocale)
    }

    public func displaySubtitle(locale: Locale) -> String {
        let pagesLabel = L10n.tr("%d page(s)", locale: locale, arguments: [pageCount])
        let trimmedFolder = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedFolder.isEmpty {
            return pagesLabel
        }
        return "\(trimmedFolder) · \(pagesLabel)"
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let recentDocument: WidgetDocumentSummary?
    public let totalDocuments: Int
    public let totalPages: Int
    public let indexedOCRPages: Int
    public let isPro: Bool
    public let isLocked: Bool
    public let updatedAt: Date

    public init(
        recentDocument: WidgetDocumentSummary?,
        totalDocuments: Int,
        totalPages: Int,
        indexedOCRPages: Int,
        isPro: Bool,
        isLocked: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.recentDocument = recentDocument
        self.totalDocuments = totalDocuments
        self.totalPages = totalPages
        self.indexedOCRPages = indexedOCRPages
        self.isPro = isPro
        self.isLocked = isLocked
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false) -> WidgetSnapshot {
        WidgetSnapshot(
            recentDocument: nil,
            totalDocuments: 0,
            totalPages: 0,
            indexedOCRPages: 0,
            isPro: isPro,
            isLocked: false,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let title = L10n.tr("Northstar Cloud Invoice #INV-2026-0418", locale: locale)
        let folder = L10n.tr("Work & Invoices", locale: locale)
        return WidgetSnapshot(
            recentDocument: WidgetDocumentSummary(
                id: UUID(),
                title: title,
                pageCount: 2,
                folderName: folder,
                hasOCR: true,
                updatedAt: Date()
            ),
            totalDocuments: 3,
            totalPages: 5,
            indexedOCRPages: 5,
            isPro: true,
            isLocked: false,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "vaultscan.widget.snapshot.v1"

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    public static func load() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }
}
