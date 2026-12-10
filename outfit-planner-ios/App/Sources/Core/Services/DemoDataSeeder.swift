import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

/// Seeds a curated, 100% local capsule wardrobe (12 garments across all categories including Accessories,
/// 3 styled outfits with canvas placements, 3 wear logs including 2 on the same day, and 1 trip packing list).
/// Generates crisp local transparent-background garment PNG cutouts via `UIGraphicsImageRenderer`.
public enum DemoDataSeeder {
    private struct SeedSpec {
        let name: String
        let category: ClothingCategory
        let accessoryType: AccessoryType?
        let color: WardrobeColor
        let seasons: [Season]
        let occasions: [Occasion]
        let tags: [String]
        let brand: String
        let priceUSD: Decimal
        let wearCount: Int
        let daysAgoWorn: Int?
        let isInLaundry: Bool
        let isFavorite: Bool
    }

    /// Inserts the demo wardrobe ONLY if the user's closet is currently empty.
    /// Returns the exact number of `ClothingItem` records inserted (`0` if already populated).
    @discardableResult
    public static func seedIfNeeded(
        in context: ModelContext,
        imageStorage: ClosetImageStorage = .shared,
        currencyCode: String = "USD",
        locale: Locale = L10n.activeLocale
    ) -> Int {
        let existingCount = (try? context.fetchCount(FetchDescriptor<ClothingItem>())) ?? 0
        guard existingCount == 0 else { return 0 }

        let now = Date()
        let specs: [SeedSpec] = [
            SeedSpec(
                name: L10n.tr("Ivory Linen Shirt", locale: locale),
                category: .tops,
                accessoryType: nil,
                color: .ivory,
                seasons: [.spring, .summer, .autumn],
                occasions: [.casual, .work, .travel],
                tags: ["linen", "capsule", "breathable"],
                brand: "Uniqlo",
                priceUSD: Decimal(string: "49.90")!,
                wearCount: 14,
                daysAgoWorn: 2,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Merino Knit Tee", locale: locale),
                category: .tops,
                accessoryType: nil,
                color: .charcoal,
                seasons: [.allSeason],
                occasions: [.casual, .work, .dateNight],
                tags: ["merino", "layering"],
                brand: "COS",
                priceUSD: Decimal(string: "69.00")!,
                wearCount: 11,
                daysAgoWorn: 4,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Terracotta Silk Blouse", locale: locale),
                category: .tops,
                accessoryType: nil,
                color: .terracotta,
                seasons: [.spring, .summer, .autumn],
                occasions: [.work, .dateNight, .formal],
                tags: ["silk", "statement"],
                brand: "Sezane",
                priceUSD: Decimal(string: "135.00")!,
                wearCount: 0,
                daysAgoWorn: nil,
                isInLaundry: false,
                isFavorite: false
            ),
            SeedSpec(
                name: L10n.tr("Navy Tailored Trousers", locale: locale),
                category: .bottoms,
                accessoryType: nil,
                color: .navy,
                seasons: [.allSeason],
                occasions: [.work, .formal, .travel],
                tags: ["tailored", "office"],
                brand: "Theory",
                priceUSD: Decimal(string: "165.00")!,
                wearCount: 18,
                daysAgoWorn: 1,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Straight Vintage Denim", locale: locale),
                category: .bottoms,
                accessoryType: nil,
                color: .blue,
                seasons: [.allSeason],
                occasions: [.casual, .travel],
                tags: ["denim", "weekend"],
                brand: "Levi's",
                priceUSD: Decimal(string: "98.00")!,
                wearCount: 22,
                daysAgoWorn: 3,
                isInLaundry: true,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Olive Midi Slip Dress", locale: locale),
                category: .dresses,
                accessoryType: nil,
                color: .olive,
                seasons: [.spring, .summer, .autumn],
                occasions: [.dateNight, .formal, .travel],
                tags: ["midi", "evening"],
                brand: "Reformation",
                priceUSD: Decimal(string: "198.00")!,
                wearCount: 2,
                daysAgoWorn: 75,
                isInLaundry: false,
                isFavorite: false
            ),
            SeedSpec(
                name: L10n.tr("Camel Wool Trench", locale: locale),
                category: .outerwear,
                accessoryType: nil,
                color: .camel,
                seasons: [.spring, .autumn, .winter],
                occasions: [.work, .casual, .travel, .formal],
                tags: ["trench", "outerwear", "capsule"],
                brand: "Massimo Dutti",
                priceUSD: Decimal(string: "249.00")!,
                wearCount: 16,
                daysAgoWorn: 5,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Espresso Leather Loafers", locale: locale),
                category: .shoes,
                accessoryType: nil,
                color: .brown,
                seasons: [.spring, .autumn, .winter, .allSeason],
                occasions: [.work, .casual, .dateNight],
                tags: ["leather", "comfortable"],
                brand: "G.H. Bass",
                priceUSD: Decimal(string: "155.00")!,
                wearCount: 20,
                daysAgoWorn: 1,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Minimalist White Sneakers", locale: locale),
                category: .shoes,
                accessoryType: nil,
                color: .white,
                seasons: [.allSeason],
                occasions: [.casual, .travel, .sport],
                tags: ["walking", "travel"],
                brand: "Veja",
                priceUSD: Decimal(string: "145.00")!,
                wearCount: 26,
                daysAgoWorn: 2,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Structured Leather Tote", locale: locale),
                category: .accessories,
                accessoryType: .bags,
                color: .brown,
                seasons: [.allSeason],
                occasions: [.work, .travel, .casual],
                tags: ["tote", "workbag"],
                brand: "Cuyana",
                priceUSD: Decimal(string: "228.00")!,
                wearCount: 30,
                daysAgoWorn: 1,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Gold Sculpted Hoops", locale: locale),
                category: .accessories,
                accessoryType: .jewelry,
                color: .mustard,
                seasons: [.allSeason],
                occasions: [.work, .dateNight, .casual, .formal],
                tags: ["gold", "everyday"],
                brand: "Mejuri",
                priceUSD: Decimal(string: "78.00")!,
                wearCount: 24,
                daysAgoWorn: 1,
                isInLaundry: false,
                isFavorite: true
            ),
            SeedSpec(
                name: L10n.tr("Cashmere Ribbed Scarf", locale: locale),
                category: .accessories,
                accessoryType: .scarves,
                color: .beige,
                seasons: [.autumn, .winter, .spring],
                occasions: [.casual, .travel, .work],
                tags: ["cashmere", "warm"],
                brand: "Everlane",
                priceUSD: Decimal(string: "110.00")!,
                wearCount: 0,
                daysAgoWorn: nil,
                isInLaundry: false,
                isFavorite: false
            )
        ]

        var insertedItems: [ClothingItem] = []
        let priceScale: Decimal = currencyCode.uppercased() == "VND" ? Decimal(25_000) : Decimal(1)

        for spec in specs {
            let scaledPrice = CurrencyFormatting.rounded(
                spec.priceUSD * priceScale,
                scale: CurrencyFormatting.fractionDigits(for: currencyCode)
            )
            let lastWorn = spec.daysAgoWorn.map { now.addingTimeInterval(-TimeInterval($0 * 86_400)) }

            let imageFiles = generateAndSaveDemoImages(
                category: spec.category,
                accessoryType: spec.accessoryType,
                color: spec.color,
                storage: imageStorage
            )

            let item = ClothingItem(
                name: spec.name,
                category: spec.category,
                accessoryType: spec.accessoryType,
                colorName: spec.color.rawValue,
                colorHex: spec.color.hex,
                seasons: spec.seasons,
                occasions: spec.occasions,
                customTags: spec.tags,
                brand: spec.brand,
                purchasePrice: scaledPrice,
                currencyCode: currencyCode,
                wearCount: spec.wearCount,
                lastWornDate: lastWorn,
                isInLaundry: spec.isInLaundry,
                isFavorite: spec.isFavorite,
                imageFilename: imageFiles.cutout,
                originalImageFilename: imageFiles.cutout,
                thumbnailFilename: imageFiles.thumb
            )
            context.insert(item)
            insertedItems.append(item)
        }

        // Create 3 styled outfits with clean canvas layouts
        guard insertedItems.count >= 11 else {
            try? context.save()
            return insertedItems.count
        }

        let workItems = [insertedItems[0], insertedItems[3], insertedItems[6], insertedItems[7], insertedItems[9], insertedItems[10]]
        let workOutfit = OutfitCombination(
            name: L10n.tr("Tailored Office Capsule", locale: locale),
            occasion: .work,
            season: .autumn,
            itemIDs: workItems.map(\.id),
            placements: CanvasLayerPlacement.defaultLayout(for: workItems),
            isFavorite: true
        )

        let weekendItems = [insertedItems[1], insertedItems[4], insertedItems[8], insertedItems[9]]
        let weekendOutfit = OutfitCombination(
            name: L10n.tr("Effortless Weekend", locale: locale),
            occasion: .casual,
            season: .allSeason,
            itemIDs: weekendItems.map(\.id),
            placements: CanvasLayerPlacement.defaultLayout(for: weekendItems),
            isFavorite: true
        )

        let eveningItems = [insertedItems[5], insertedItems[6], insertedItems[7], insertedItems[10]]
        let eveningOutfit = OutfitCombination(
            name: L10n.tr("Gallery Dinner Look", locale: locale),
            occasion: .dateNight,
            season: .autumn,
            itemIDs: eveningItems.map(\.id),
            placements: CanvasLayerPlacement.defaultLayout(for: eveningItems),
            isFavorite: false
        )

        context.insert(workOutfit)
        context.insert(weekendOutfit)
        context.insert(eveningOutfit)

        // Seed 3 wear logs including 2 time slots on today's date to demonstrate multi-outfit logging
        let todayMorningLog = OutfitLogEntry(
            date: now,
            timeSlot: .day,
            outfitID: workOutfit.id,
            outfitNameSnapshot: workOutfit.name,
            itemIDs: workOutfit.itemIDs,
            notes: L10n.tr("Client review & studio lunch", locale: locale)
        )
        let todayEveningLog = OutfitLogEntry(
            date: now,
            timeSlot: .evening,
            outfitID: eveningOutfit.id,
            outfitNameSnapshot: eveningOutfit.name,
            itemIDs: eveningOutfit.itemIDs,
            notes: L10n.tr("Dinner downtown", locale: locale)
        )
        let twoDaysAgoLog = OutfitLogEntry(
            date: now.addingTimeInterval(-2 * 86_400),
            timeSlot: .day,
            outfitID: weekendOutfit.id,
            outfitNameSnapshot: weekendOutfit.name,
            itemIDs: weekendOutfit.itemIDs,
            notes: L10n.tr("Coffee walk", locale: locale)
        )
        context.insert(todayMorningLog)
        context.insert(todayEveningLog)
        context.insert(twoDaysAgoLog)

        // Seed 1 Trip Packing List showcasing automatic deduplication across outfits
        let trip = PackingList(
            tripName: L10n.tr("Kyoto Weekend Escape", locale: locale),
            destination: "Kyoto",
            startDate: now.addingTimeInterval(5 * 86_400),
            endDate: now.addingTimeInterval(8 * 86_400),
            outfitIDs: [workOutfit.id, weekendOutfit.id, eveningOutfit.id],
            extraChecklistItems: [
                PackingExtraItem(title: L10n.tr("Passport & Travel Documents", locale: locale), isPacked: true),
                PackingExtraItem(title: L10n.tr("USB-C Charger & Adapter", locale: locale), isPacked: false),
                PackingExtraItem(title: L10n.tr("Skincare Travel Kit", locale: locale), isPacked: false)
            ],
            packedItemIDs: [insertedItems[0].id, insertedItems[6].id]
        )
        context.insert(trip)

        try? context.save()
        return insertedItems.count
    }

    private static func generateAndSaveDemoImages(
        category: ClothingCategory,
        accessoryType: AccessoryType?,
        color: WardrobeColor,
        storage: ClosetImageStorage
    ) -> (cutout: String?, thumb: String?) {
        #if canImport(UIKit)
        let symbol = accessoryType?.symbolName ?? category.symbolName
        let image = renderStylizedGarmentCutout(symbolName: symbol, color: color)
        let cutoutFile = try? storage.saveImage(image, prefix: "demo", maxDimension: 512)
        let thumbFile = try? storage.saveThumbnail(from: image, prefix: "demothumb", maxDimension: 240)
        return (cutoutFile, thumbFile)
        #else
        return (nil, nil)
        #endif
    }

    #if canImport(UIKit)
    /// Renders a clean transparent-background flat-lay garment badge with subtle fabric sheen and crisp SF Symbol.
    public static func renderStylizedGarmentCutout(
        symbolName: String,
        color: WardrobeColor,
        size: CGSize = CGSize(width: 420, height: 420)
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false

        let rgb = color.rgb
        let darkerSystemColors = UIAccessibility.isDarkerSystemColorsEnabled
        let baseColor = UIColor(red: rgb.r, green: rgb.g, blue: rgb.b, alpha: 1.0)
        let luminance = 0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b
        let iconTint: UIColor = luminance > 0.68
            ? UIColor(red: darkerSystemColors ? 0.08 : 0.16, green: darkerSystemColors ? 0.07 : 0.15, blue: darkerSystemColors ? 0.06 : 0.14, alpha: darkerSystemColors ? 1.0 : 0.92)
            : UIColor(red: 0.98, green: 0.97, blue: 0.95, alpha: darkerSystemColors ? 1.0 : 0.96)
        let borderTint: UIColor = luminance > 0.78
            ? UIColor(red: 0.18, green: 0.16, blue: 0.14, alpha: darkerSystemColors ? 0.34 : 0.16)
            : UIColor.white.withAlphaComponent(darkerSystemColors ? 0.34 : 0.18)

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let insetRect = CGRect(x: 42, y: 42, width: size.width - 84, height: size.height - 84)
            let silhouettePath = UIBezierPath(roundedRect: insetRect, cornerRadius: 88)

            // Soft editorial contact shadow
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 14), blur: 24, color: UIColor.black.withAlphaComponent(0.14).cgColor)
            baseColor.setFill()
            silhouettePath.fill()
            cg.restoreGState()

            // Subtle top-to-bottom fabric gradient highlight
            cg.saveGState()
            silhouettePath.addClip()
            let topHighlight = UIColor.white.withAlphaComponent(luminance > 0.6 ? 0.20 : 0.14).cgColor
            let bottomShade = UIColor.black.withAlphaComponent(luminance > 0.6 ? 0.06 : 0.18).cgColor
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [topHighlight, bottomShade] as CFArray,
                locations: [0.0, 1.0]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: insetRect.midX, y: insetRect.minY),
                    end: CGPoint(x: insetRect.midX, y: insetRect.maxY),
                    options: []
                )
            }
            cg.restoreGState()

            // Subtle stitched border ring
            let stitchRect = insetRect.insetBy(dx: 12, dy: 12)
            let stitchPath = UIBezierPath(roundedRect: stitchRect, cornerRadius: 76)
            stitchPath.lineWidth = 2.5
            let pattern: [CGFloat] = [8, 8]
            stitchPath.setLineDash(pattern, count: pattern.count, phase: 0)
            borderTint.setStroke()
            stitchPath.stroke()

            // Crisp SF Symbol centered inside the silhouette
            let symbolConfig = UIImage.SymbolConfiguration(pointSize: 136, weight: .medium)
            let symbolImage = (UIImage(systemName: symbolName, withConfiguration: symbolConfig)
                ?? UIImage(systemName: "tshirt.fill", withConfiguration: symbolConfig))?
                .withTintColor(iconTint, renderingMode: .alwaysOriginal)

            if let symbolImage {
                let symSize = symbolImage.size
                let maxSym: CGFloat = 185
                let scale = min(1.0, min(maxSym / max(1, symSize.width), maxSym / max(1, symSize.height)))
                let drawSize = CGSize(width: symSize.width * scale, height: symSize.height * scale)
                let drawOrigin = CGPoint(
                    x: (size.width - drawSize.width) * 0.5,
                    y: (size.height - drawSize.height) * 0.5
                )
                symbolImage.draw(in: CGRect(origin: drawOrigin, size: drawSize))
            }
        }
    }
    #endif
}
