import Foundation

/// Normalized, lossless canvas transform for one garment layer inside an `OutfitCombination`.
/// Coordinates live in `0.05 ... 0.95` relative to the canvas container so layouts stay crisp
/// across iPhone and iPad screen sizes and NEVER snap back after drag/scale/rotate gestures.
public struct CanvasLayerPlacement: Codable, Identifiable, Hashable, Sendable {
    public static let minPosition: Double = 0.05
    public static let maxPosition: Double = 0.95
    public static let minScale: Double = 0.35
    public static let maxScale: Double = 2.50

    public let itemID: UUID
    public var normalizedX: Double
    public var normalizedY: Double
    public var scale: Double
    public var rotationDegrees: Double
    public var zIndex: Int

    public var id: UUID { itemID }

    public init(
        itemID: UUID,
        normalizedX: Double = 0.5,
        normalizedY: Double = 0.5,
        scale: Double = 1.0,
        rotationDegrees: Double = 0.0,
        zIndex: Int = 0
    ) {
        self.itemID = itemID
        self.normalizedX = Self.clamp(normalizedX, min: Self.minPosition, max: Self.maxPosition)
        self.normalizedY = Self.clamp(normalizedY, min: Self.minPosition, max: Self.maxPosition)
        self.scale = Self.clamp(scale, min: Self.minScale, max: Self.maxScale)
        self.rotationDegrees = Self.normalizeAngle(rotationDegrees)
        self.zIndex = zIndex
    }

    public func clamped() -> CanvasLayerPlacement {
        CanvasLayerPlacement(
            itemID: itemID,
            normalizedX: normalizedX,
            normalizedY: normalizedY,
            scale: scale,
            rotationDegrees: rotationDegrees,
            zIndex: zIndex
        )
    }

    /// Commits a drag gesture translation in canvas points into clamped normalized coordinates.
    public mutating func applyTranslation(
        dx: Double,
        dy: Double,
        canvasWidth: Double,
        canvasHeight: Double
    ) {
        guard canvasWidth > 1, canvasHeight > 1 else { return }
        normalizedX = Self.clamp(normalizedX + (dx / canvasWidth), min: Self.minPosition, max: Self.maxPosition)
        normalizedY = Self.clamp(normalizedY + (dy / canvasHeight), min: Self.minPosition, max: Self.maxPosition)
    }

    /// Commits a magnification gesture factor relative to the layer's current scale.
    public mutating func applyScale(_ factor: Double) {
        guard factor.isFinite, factor > 0 else { return }
        scale = Self.clamp(scale * factor, min: Self.minScale, max: Self.maxScale)
    }

    /// Commits a rotation delta in degrees, normalized cleanly into `[-180, 180]`.
    public mutating func applyRotation(deltaDegrees: Double) {
        guard deltaDegrees.isFinite else { return }
        rotationDegrees = Self.normalizeAngle(rotationDegrees + deltaDegrees)
    }

    public static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        guard value.isFinite else { return (lower + upper) * 0.5 }
        return Swift.max(lower, Swift.min(upper, value))
    }

    public static func normalizeAngle(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return 0 }
        var normalized = degrees.truncatingRemainder(dividingBy: 360.0)
        if normalized > 180.0 {
            normalized -= 360.0
        } else if normalized < -180.0 {
            normalized += 360.0
        }
        return normalized
    }

    /// Computes a balanced, editorial lookbook layout for a set of garments so outfits look
    /// polished immediately before the user even touches the canvas.
    public static func defaultLayout(for items: [ClothingItem]) -> [CanvasLayerPlacement] {
        var placements: [CanvasLayerPlacement] = []
        var zCounter = 1

        let ordered = items.sorted { lhs, rhs in
            if lhs.category.sortOrder != rhs.category.sortOrder {
                return lhs.category.sortOrder < rhs.category.sortOrder
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        let hasOuterwear = ordered.contains { $0.category == .outerwear }
        let hasAccessories = ordered.contains { $0.category == .accessories }

        var topIndex = 0
        var bottomIndex = 0
        var dressIndex = 0
        var outerwearIndex = 0
        var shoeIndex = 0
        var accessoryIndex = 0

        for item in ordered {
            let x: Double
            let y: Double
            let scale: Double

            switch item.category {
            case .outerwear:
                x = 0.25 + Double(outerwearIndex) * 0.06
                y = 0.30 + Double(outerwearIndex) * 0.05
                scale = 0.96
                outerwearIndex += 1

            case .tops:
                x = hasOuterwear ? 0.54 : (hasAccessories ? 0.42 : 0.50)
                y = 0.27 + Double(topIndex) * 0.05
                scale = 0.98
                topIndex += 1

            case .dresses:
                x = hasOuterwear ? 0.52 : (hasAccessories ? 0.42 : 0.50)
                y = 0.44 + Double(dressIndex) * 0.05
                scale = 1.12
                dressIndex += 1

            case .bottoms:
                x = hasAccessories ? 0.43 : 0.50
                y = 0.57 + Double(bottomIndex) * 0.05
                scale = 0.98
                bottomIndex += 1

            case .shoes:
                x = hasAccessories ? 0.44 : 0.50
                y = 0.83 + Double(shoeIndex) * 0.03
                scale = 0.82
                shoeIndex += 1

            case .accessories:
                // Arrange accessories gracefully down the right editorial column
                let columnOffset = (accessoryIndex % 2 == 0) ? 0.78 : 0.22
                let rowY = 0.24 + Double(accessoryIndex / 2) * 0.25 + (accessoryIndex % 2 == 1 ? 0.42 : 0.0)
                x = (accessoryIndex < 3) ? 0.78 : columnOffset
                y = (accessoryIndex < 3) ? (0.24 + Double(accessoryIndex) * 0.26) : rowY
                scale = 0.72
                accessoryIndex += 1
            }

            placements.append(
                CanvasLayerPlacement(
                    itemID: item.id,
                    normalizedX: x,
                    normalizedY: y,
                    scale: scale,
                    rotationDegrees: 0,
                    zIndex: zCounter
                )
            )
            zCounter += 1
        }

        return placements
    }
}
