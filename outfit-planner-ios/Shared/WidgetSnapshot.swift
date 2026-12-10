import Foundation

public struct WidgetGarmentThumb: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let categoryRaw: String
    public let colorHex: String
    public let symbolName: String
    public let thumbnailFilename: String?

    public init(
        id: UUID,
        name: String,
        categoryRaw: String,
        colorHex: String,
        symbolName: String,
        thumbnailFilename: String? = nil
    ) {
        self.id = id
        self.name = name
        self.categoryRaw = categoryRaw
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.thumbnailFilename = thumbnailFilename
    }
}

public struct WidgetPlannedOutfit: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let outfitID: UUID?
    public let outfitName: String
    public let timeSlotRaw: String
    public let occasionRaw: String
    public let itemCount: Int
    public let garments: [WidgetGarmentThumb]

    public init(
        id: UUID = UUID(),
        outfitID: UUID?,
        outfitName: String,
        timeSlotRaw: String,
        occasionRaw: String,
        itemCount: Int,
        garments: [WidgetGarmentThumb]
    ) {
        self.id = id
        self.outfitID = outfitID
        self.outfitName = outfitName
        self.timeSlotRaw = timeSlotRaw
        self.occasionRaw = occasionRaw
        self.itemCount = itemCount
        self.garments = garments
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let updatedAt: Date
    public let isPro: Bool
    public let totalItemsCount: Int
    public let totalOutfitsCount: Int
    public let laundryItemsCount: Int
    public let wornTodayCount: Int
    public let unwornItemsCount: Int
    public let todayOutfits: [WidgetPlannedOutfit]
    public let suggestedOutfitName: String?

    public init(
        updatedAt: Date = Date(),
        isPro: Bool = false,
        totalItemsCount: Int = 0,
        totalOutfitsCount: Int = 0,
        laundryItemsCount: Int = 0,
        wornTodayCount: Int = 0,
        unwornItemsCount: Int = 0,
        todayOutfits: [WidgetPlannedOutfit] = [],
        suggestedOutfitName: String? = nil
    ) {
        self.updatedAt = updatedAt
        self.isPro = isPro
        self.totalItemsCount = totalItemsCount
        self.totalOutfitsCount = totalOutfitsCount
        self.laundryItemsCount = laundryItemsCount
        self.wornTodayCount = wornTodayCount
        self.unwornItemsCount = unwornItemsCount
        self.todayOutfits = todayOutfits
        self.suggestedOutfitName = suggestedOutfitName
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let sampleGarments = [
            WidgetGarmentThumb(
                id: UUID(),
                name: L10n.tr("Linen Shirt", locale: locale),
                categoryRaw: "tops",
                colorHex: "#F3EFE6",
                symbolName: "tshirt.fill"
            ),
            WidgetGarmentThumb(
                id: UUID(),
                name: L10n.tr("Tailored Trousers", locale: locale),
                categoryRaw: "bottoms",
                colorHex: "#1F3251",
                symbolName: "figure.stand"
            ),
            WidgetGarmentThumb(
                id: UUID(),
                name: L10n.tr("Leather Loafers", locale: locale),
                categoryRaw: "shoes",
                colorHex: "#6E4B3A",
                symbolName: "shoe.fill"
            )
        ]

        return WidgetSnapshot(
            updatedAt: Date(),
            isPro: false,
            totalItemsCount: 12,
            totalOutfitsCount: 3,
            laundryItemsCount: 1,
            wornTodayCount: 1,
            unwornItemsCount: 2,
            todayOutfits: [
                WidgetPlannedOutfit(
                    outfitID: nil,
                    outfitName: L10n.tr("Smart Casual Day", locale: locale),
                    timeSlotRaw: "day",
                    occasionRaw: "work",
                    itemCount: 3,
                    garments: sampleGarments
                )
            ],
            suggestedOutfitName: L10n.tr("Weekend Linen Look", locale: locale)
        )
    }
}

public enum WidgetSnapshotStore {
    private static let storageKey = "closetcraft.widget.snapshot.v1"

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
    }

    public static func save(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        sharedDefaults.set(data, forKey: storageKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public static func load() -> WidgetSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = sharedDefaults.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }

        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }

        return WidgetSnapshot(
            updatedAt: Date(),
            isPro: false,
            totalItemsCount: 0,
            totalOutfitsCount: 0,
            laundryItemsCount: 0,
            wornTodayCount: 0,
            unwornItemsCount: 0,
            todayOutfits: [],
            suggestedOutfitName: nil
        )
    }

    /// Resolves a garment thumbnail filename stored inside the shared App Group container
    /// so WidgetExtension can safely display real cutout thumbnails alongside symbol fallbacks.
    public static func sharedImageURL(for filename: String) -> URL? {
        let sanitized = (filename as NSString).lastPathComponent
        guard !sanitized.isEmpty else { return nil }

        if let groupRoot = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConstants.appGroupID) {
            let url = groupRoot
                .appendingPathComponent(AppConstants.imagesDirectoryName, isDirectory: true)
                .appendingPathComponent(sanitized)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }
}
