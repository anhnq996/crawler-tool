import SwiftData
import SwiftUI

/// Static editorial mini-collage preview rendering an outfit's persisted `CanvasLayerPlacement`s.
/// Reused across Saved Outfits cards, Smart Suggester cards, and Calendar rows.
struct OutfitCollagePreviewView: View {
    let placements: [CanvasLayerPlacement]
    let itemsByID: [UUID: ClothingItem]
    var cornerRadius: CGFloat = 14

    private var orderedPlacements: [CanvasLayerPlacement] {
        placements.sorted { $0.zIndex < $1.zIndex }
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let baseDim = min(size.width, size.height) * 0.38

            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(ThemeColors.bgSubtle)

                if orderedPlacements.isEmpty {
                    Image(systemName: "square.stack.3d.up")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.textTertiary)
                } else {
                    ForEach(orderedPlacements) { layer in
                        if let item = itemsByID[layer.itemID] {
                            GarmentImageView(
                                item: item,
                                preferThumbnail: true,
                                contentMode: .fit,
                                cornerRadius: 8,
                                showsStageBackground: false
                            )
                            .frame(width: baseDim, height: baseDim)
                            .scaleEffect(CGFloat(layer.scale))
                            .rotationEffect(.degrees(layer.rotationDegrees))
                            .position(
                                x: CGFloat(layer.normalizedX) * size.width,
                                y: CGFloat(layer.normalizedY) * size.height
                            )
                            .zIndex(Double(layer.zIndex))
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

/// Interactive Outfit Canvas Editor with direct-manipulation Drag, Magnify, and Rotate gestures
/// committing normalized `CanvasLayerPlacement` coordinates cleanly with zero snap-back.
struct OutfitCanvasEditorView: View {
    private enum Field: Hashable {
        case name
        case notes
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]

    let editingOutfit: OutfitCombination?
    let initialItems: [ClothingItem]
    let initialPlacements: [CanvasLayerPlacement]
    let initialName: String
    let initialOccasion: Occasion
    let initialSeason: Season

    @State private var outfitName: String = ""
    @State private var occasion: Occasion = .casual
    @State private var season: Season = Season.current()
    @State private var isFavorite: Bool = false
    @State private var notes: String = ""
    @State private var placements: [CanvasLayerPlacement] = []
    @State private var selectedItemID: UUID? = nil
    @State private var showPiecePicker = false
    @State private var validationError: String? = nil
    @State private var showDeleteConfirm = false
    @State private var didPopulateInitialState = false
    @State private var didAutoPersistCanvasChanges = false
    @FocusState private var focusedField: Field?

    init(
        editingOutfit: OutfitCombination? = nil,
        initialItems: [ClothingItem] = [],
        initialPlacements: [CanvasLayerPlacement] = [],
        initialName: String = "",
        initialOccasion: Occasion = .casual,
        initialSeason: Season = Season.current()
    ) {
        self.editingOutfit = editingOutfit
        self.initialItems = initialItems
        self.initialPlacements = initialPlacements
        self.initialName = initialName
        self.initialOccasion = initialOccasion
        self.initialSeason = initialSeason
    }

    private var itemsByID: [UUID: ClothingItem] {
        Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var activeGarments: [ClothingItem] {
        placements
            .sorted { $0.zIndex < $1.zIndex }
            .compactMap { itemsByID[$0.itemID] }
    }

    private var selectedItem: ClothingItem? {
        selectedItemID.flatMap { itemsByID[$0] }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let validationError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(ThemeColors.statusUnworn)
                            Text(validationError)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.statusUnworn)
                            Spacer()
                        }
                        .closetCard(
                            padding: 12,
                            cornerRadius: 14,
                            fill: ThemeColors.statusUnwornBg,
                            border: ThemeColors.statusUnworn.opacity(0.28),
                            showsShadow: false
                        )
                    }

                    // Interactive Lookbook Canvas Card
                    interactiveCanvasCard

                    // Selected layer quick precision controls
                    if let selectedID = selectedItemID, let item = selectedItem {
                        selectedLayerControlsBar(itemID: selectedID, item: item)
                    }

                    // Action bar: Add Pieces & Reset Layout
                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.selection()
                            showPiecePicker = true
                        } label: {
                            Label(L10n.tr("Add Pieces", locale: locale), systemImage: "plus.square.on.square")
                        }
                        .buttonStyle(ClosetPrimaryButtonStyle())

                        Button {
                            HapticEngine.selection()
                            resetLayout()
                        } label: {
                            Label(L10n.tr("Reset Layout", locale: locale), systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(ClosetSecondaryButtonStyle())
                        .disabled(placements.isEmpty)
                    }

                    // Outfit Metadata Card
                    metadataCard

                    if editingOutfit != nil {
                        Button(role: .destructive) {
                            HapticEngine.warning()
                            showDeleteConfirm = true
                        } label: {
                            Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                        }
                        .buttonStyle(.bordered)
                        .tint(ThemeColors.statusUnworn)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(
                editingOutfit != nil
                    ? L10n.tr("Edit Outfit", locale: locale)
                    : L10n.tr("New Outfit", locale: locale)
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveOutfit()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                populateInitialState()
            }
            .onDisappear {
                if didAutoPersistCanvasChanges {
                    didAutoPersistCanvasChanges = false
                    ClosetSyncService.syncAll(
                        modelContext: modelContext,
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        saveAutoSnapshot: true
                    )
                }
            }
            .sheet(isPresented: $showPiecePicker) {
                GarmentMultiPickerSheet(
                    allItems: allItems,
                    selectedIDs: Set(placements.map(\.itemID))
                ) { chosenItems in
                    applySelectedItems(chosenItems)
                }
                .environment(\.locale, locale)
            }
            .confirmationDialog(
                L10n.tr("Delete", locale: locale),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    deleteEditingOutfit()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            }
        }
    }

    // MARK: - Interactive Canvas

    private var interactiveCanvasCard: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                let canvasSize = geo.size

                ZStack {
                    // Warm lookbook paper backdrop
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(ThemeColors.bgElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                        )
                        .onTapGesture {
                            selectedItemID = nil
                        }

                    if placements.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "square.stack.3d.up")
                                .font(.largeTitle)
                                .foregroundStyle(ThemeColors.textTertiary)
                            Text(L10n.tr("Add Pieces", locale: locale))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        .onTapGesture {
                            showPiecePicker = true
                        }
                    } else {
                        ForEach(placements.sorted { $0.zIndex < $1.zIndex }) { layer in
                            if let item = itemsByID[layer.itemID] {
                                InteractiveCanvasLayer(
                                    item: item,
                                    placement: layer,
                                    canvasSize: canvasSize,
                                    isSelected: selectedItemID == layer.itemID,
                                    onSelect: {
                                        selectedItemID = layer.itemID
                                    },
                                    onMutate: { mutate in
                                        mutatePlacement(itemID: layer.itemID, mutate)
                                    }
                                )
                                .zIndex(Double(layer.zIndex))
                            }
                        }
                    }
                }
                .coordinateSpace(name: "outfitCanvas")
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .frame(height: 370)

            Text(L10n.tr("Drag, pinch, or rotate any garment — positions save automatically.", locale: locale))
                .font(.caption)
                .foregroundStyle(ThemeColors.textTertiary)
                .multilineTextAlignment(.center)
        }
    }

    private func selectedLayerControlsBar(itemID: UUID, item: ClothingItem) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: item.colorHex))
                    .frame(width: 10, height: 10)
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)
                Spacer()
                Button {
                    HapticEngine.selection()
                    bringLayerToFront(itemID: itemID)
                } label: {
                    Label(L10n.tr("Bring to Front", locale: locale), systemImage: "square.3.layers.3d.top.filled")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(ThemeColors.accentPrimary)
            }

            HStack(spacing: 8) {
                layerNudgeButton(icon: "minus.magnifyingglass", label: L10n.tr("Zoom out", locale: locale)) {
                    mutatePlacement(itemID: itemID) { $0.applyScale(0.90) }
                }
                layerNudgeButton(icon: "plus.magnifyingglass", label: L10n.tr("Zoom in", locale: locale)) {
                    mutatePlacement(itemID: itemID) { $0.applyScale(1.10) }
                }
                layerNudgeButton(icon: "rotate.left", label: L10n.tr("Rotate left", locale: locale)) {
                    mutatePlacement(itemID: itemID) { $0.applyRotation(deltaDegrees: -12) }
                }
                layerNudgeButton(icon: "rotate.right", label: L10n.tr("Rotate right", locale: locale)) {
                    mutatePlacement(itemID: itemID) { $0.applyRotation(deltaDegrees: 12) }
                }

                Spacer()

                Button(role: .destructive) {
                    HapticEngine.impact(.light)
                    removeLayer(itemID: itemID)
                } label: {
                    Image(systemName: "trash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.statusUnworn)
                        .frame(width: 36, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(ThemeColors.statusUnwornBg)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.tr("Delete", locale: locale))
            }
        }
        .closetCard(padding: 12, cornerRadius: 16, showsShadow: false)
    }

    private func layerNudgeButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textPrimary)
                .frame(width: 38, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Metadata Card

    private var metadataCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("Outfit Name", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                TextField(L10n.tr("Outfit Name", locale: locale), text: $outfitName)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.done)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(ThemeColors.bgSubtle)
                    )
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Occasions", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Picker("", selection: $occasion) {
                        ForEach(Occasion.allCases) { occ in
                            Text(occ.localizedTitle(locale: locale)).tag(occ)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(ThemeColors.accentPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Seasons", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Picker("", selection: $season) {
                        ForEach(Season.allCases) { s in
                            Text(s.localizedTitle(locale: locale)).tag(s)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(ThemeColors.accentPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Toggle(L10n.tr("Favorites", locale: locale), isOn: $isFavorite)
                .tint(ThemeColors.accentPrimary)

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("Notes", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                TextField(L10n.tr("Notes", locale: locale), text: $notes, axis: .vertical)
                    .focused($focusedField, equals: .notes)
                    .lineLimit(2...4)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(ThemeColors.bgSubtle)
                    )
            }
        }
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - State & Persistence

    private func populateInitialState() {
        guard !didPopulateInitialState else { return }
        didPopulateInitialState = true

        if let existing = editingOutfit {
            outfitName = existing.name
            occasion = existing.occasion
            season = existing.season
            isFavorite = existing.isFavorite
            notes = existing.notes
            let freshItems = (try? modelContext.fetch(FetchDescriptor<ClothingItem>())) ?? allItems
            if !freshItems.isEmpty || existing.itemIDs.isEmpty {
                existing.syncPlacements(with: freshItems)
            }
            placements = existing.placements
        } else {
            outfitName = initialName
            occasion = initialOccasion
            season = initialSeason
            if !initialPlacements.isEmpty {
                placements = initialPlacements
            } else if !initialItems.isEmpty {
                placements = CanvasLayerPlacement.defaultLayout(for: initialItems)
            }
        }
    }

    private func commitPlacement(_ updated: CanvasLayerPlacement) {
        let clean = updated.clamped()
        if let idx = placements.firstIndex(where: { $0.itemID == clean.itemID }) {
            placements[idx] = clean
        } else {
            placements.append(clean)
        }
        // Immediately persist edits on existing outfits so coordinates survive dismissal/backgrounding
        if let existing = editingOutfit {
            existing.updatePlacement(clean)
            try? modelContext.save()
            didAutoPersistCanvasChanges = true
        }
    }

    private func mutatePlacement(itemID: UUID, _ transform: (inout CanvasLayerPlacement) -> Void) {
        guard let idx = placements.firstIndex(where: { $0.itemID == itemID }) else { return }
        var copy = placements[idx]
        transform(&copy)
        commitPlacement(copy)
    }

    private func bringLayerToFront(itemID: UUID) {
        guard let idx = placements.firstIndex(where: { $0.itemID == itemID }) else { return }
        let maxZ = placements.map(\.zIndex).max() ?? 0
        placements[idx].zIndex = maxZ + 1
        let sorted = placements.sorted { $0.zIndex < $1.zIndex }
        placements = sorted.enumerated().map { offset, layer in
            var copy = layer
            copy.zIndex = offset + 1
            return copy
        }
        if let existing = editingOutfit {
            existing.bringToFront(itemID: itemID)
            try? modelContext.save()
            didAutoPersistCanvasChanges = true
        }
    }

    private func removeLayer(itemID: UUID) {
        placements.removeAll { $0.itemID == itemID }
        if selectedItemID == itemID {
            selectedItemID = nil
        }
        if let existing = editingOutfit {
            existing.placements = placements
            existing.itemIDs = placements.map(\.itemID)
            try? modelContext.save()
            didAutoPersistCanvasChanges = true
        }
    }

    private func applySelectedItems(_ chosenItems: [ClothingItem]) {
        let existingByID = Dictionary(placements.map { ($0.itemID, $0) }, uniquingKeysWith: { _, latest in latest })
        let defaultsByID = Dictionary(
            CanvasLayerPlacement.defaultLayout(for: chosenItems).map { ($0.itemID, $0) },
            uniquingKeysWith: { _, latest in latest }
        )
        var maxZ = existingByID.values.map(\.zIndex).max() ?? 0
        var merged: [CanvasLayerPlacement] = []

        for item in chosenItems {
            if let kept = existingByID[item.id] {
                merged.append(kept.clamped())
            } else if var fresh = defaultsByID[item.id] {
                maxZ += 1
                fresh.zIndex = maxZ
                merged.append(fresh.clamped())
            } else {
                maxZ += 1
                merged.append(CanvasLayerPlacement(itemID: item.id, zIndex: maxZ))
            }
        }
        placements = merged
    }

    private func resetLayout() {
        let garments = activeGarments
        guard !garments.isEmpty else { return }
        placements = CanvasLayerPlacement.defaultLayout(for: garments)
        if let existing = editingOutfit {
            existing.placements = placements
            try? modelContext.save()
            didAutoPersistCanvasChanges = true
        }
    }

    private func saveOutfit() {
        focusedField = nil
        validationError = nil

        let trimmedName = outfitName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !placements.isEmpty else {
            validationError = L10n.tr("Please enter an outfit name and select at least one garment.", locale: locale)
            HapticEngine.warning()
            return
        }

        let cleanPlacements = placements.map { $0.clamped() }
        let orderedIDs = cleanPlacements.map(\.itemID)

        if let existing = editingOutfit {
            existing.name = trimmedName
            existing.occasion = occasion
            existing.season = season
            existing.isFavorite = isFavorite
            existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.itemIDs = orderedIDs
            existing.placements = cleanPlacements
            existing.updatedAt = Date()
        } else {
            let created = OutfitCombination(
                name: trimmedName,
                occasion: occasion,
                season: season,
                itemIDs: orderedIDs,
                placements: cleanPlacements,
                isFavorite: isFavorite,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            modelContext.insert(created)
        }

        try? modelContext.save()
        didAutoPersistCanvasChanges = false
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.success()
        dismiss()
    }

    private func deleteEditingOutfit() {
        guard let existing = editingOutfit else { return }
        modelContext.delete(existing)
        try? modelContext.save()
        didAutoPersistCanvasChanges = false
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.impact(.medium)
        dismiss()
    }
}

// MARK: - Zero Snap-Back Interactive Garment Layer

private struct InteractiveCanvasLayer: View {
    let item: ClothingItem
    let placement: CanvasLayerPlacement
    let canvasSize: CGSize
    let isSelected: Bool
    let onSelect: () -> Void
    let onMutate: ((inout CanvasLayerPlacement) -> Void) -> Void

    @State private var dragTranslation: CGSize = .zero
    @State private var liveMagnification: CGFloat = 1.0
    @State private var liveRotation: Angle = .zero

    private var baseDimension: CGFloat {
        max(80, min(canvasSize.width, canvasSize.height) * 0.34)
    }

    private var renderedScale: CGFloat {
        let combined = placement.scale * Double(liveMagnification)
        return CGFloat(CanvasLayerPlacement.clamp(combined, min: CanvasLayerPlacement.minScale, max: CanvasLayerPlacement.maxScale))
    }

    private var renderedRotation: Angle {
        .degrees(placement.rotationDegrees) + liveRotation
    }

    private var renderedPosition: CGPoint {
        let baseX = CGFloat(placement.normalizedX) * canvasSize.width
        let baseY = CGFloat(placement.normalizedY) * canvasSize.height
        let minX = CGFloat(CanvasLayerPlacement.minPosition) * canvasSize.width
        let maxX = CGFloat(CanvasLayerPlacement.maxPosition) * canvasSize.width
        let minY = CGFloat(CanvasLayerPlacement.minPosition) * canvasSize.height
        let maxY = CGFloat(CanvasLayerPlacement.maxPosition) * canvasSize.height

        let clampedX = min(maxX, max(minX, baseX + dragTranslation.width))
        let clampedY = min(maxY, max(minY, baseY + dragTranslation.height))
        return CGPoint(x: clampedX, y: clampedY)
    }

    var body: some View {
        let dragGesture = DragGesture(minimumDistance: 2, coordinateSpace: .named("outfitCanvas"))
            .onChanged { value in
                if !isSelected {
                    onSelect()
                }
                dragTranslation = value.translation
            }
            .onEnded { value in
                let dx = Double(value.translation.width)
                let dy = Double(value.translation.height)
                let width = Double(canvasSize.width)
                let height = Double(canvasSize.height)
                dragTranslation = .zero
                onMutate { layer in
                    layer.applyTranslation(
                        dx: dx,
                        dy: dy,
                        canvasWidth: width,
                        canvasHeight: height
                    )
                }
            }

        let magnifyGesture = MagnifyGesture()
            .onChanged { value in
                if !isSelected {
                    onSelect()
                }
                liveMagnification = value.magnification
            }
            .onEnded { value in
                let factor = Double(value.magnification)
                liveMagnification = 1.0
                onMutate { layer in
                    layer.applyScale(factor)
                }
            }

        let rotateGesture = RotateGesture()
            .onChanged { value in
                if !isSelected {
                    onSelect()
                }
                liveRotation = value.rotation
            }
            .onEnded { value in
                let delta = value.rotation.degrees
                liveRotation = .zero
                onMutate { layer in
                    layer.applyRotation(deltaDegrees: delta)
                }
            }

        GarmentImageView(
            item: item,
            preferThumbnail: false,
            contentMode: .fit,
            cornerRadius: 12,
            showsStageBackground: false
        )
        .frame(width: baseDimension, height: baseDimension)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isSelected ? ThemeColors.accentPrimary : Color.clear,
                    style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            HapticEngine.selection()
            onSelect()
        }
        .highPriorityGesture(
            dragGesture
                .simultaneously(with: magnifyGesture)
                .simultaneously(with: rotateGesture)
        )
        .scaleEffect(renderedScale)
        .rotationEffect(renderedRotation)
        .position(renderedPosition)
    }
}

// MARK: - Garment Multi-Picker Sheet (Includes Accessories)

struct GarmentMultiPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let allItems: [ClothingItem]
    @State private var selectedIDs: Set<UUID>
    let onApply: ([ClothingItem]) -> Void

    @State private var selectedCategory: ClothingCategory? = nil
    @State private var searchText = ""

    init(
        allItems: [ClothingItem],
        selectedIDs: Set<UUID>,
        onApply: @escaping ([ClothingItem]) -> Void
    ) {
        self.allItems = allItems
        self._selectedIDs = State(initialValue: selectedIDs)
        self.onApply = onApply
    }

    private var filteredItems: [ClothingItem] {
        allItems.filter { item in
            if let selectedCategory, item.category != selectedCategory {
                return false
            }
            if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return item.matchesSearch(searchText, locale: locale)
            }
            return true
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Category filter chips (including Accessories)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        pickerCategoryChip(title: L10n.tr("All", locale: locale), category: nil)
                        ForEach(ClothingCategory.allCases) { cat in
                            pickerCategoryChip(title: cat.localizedTitle(locale: locale), category: cat)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .scrollIndicators(.hidden)

                List(filteredItems) { item in
                    let isSelected = selectedIDs.contains(item.id)
                    Button {
                        HapticEngine.selection()
                        if isSelected {
                            selectedIDs.remove(item.id)
                        } else {
                            selectedIDs.insert(item.id)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            GarmentImageView(
                                item: item,
                                preferThumbnail: true,
                                contentMode: .fit,
                                cornerRadius: 10,
                                showsStageBackground: true
                            )
                            .frame(width: 48, height: 48)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    Text(item.category.localizedTitle(locale: locale))
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                    if item.isInLaundry {
                                        Text(L10n.tr("Laundry", locale: locale))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(ThemeColors.statusLaundry)
                                    }
                                }
                            }

                            Spacer()

                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isSelected ? ThemeColors.accentPrimary : ThemeColors.textTertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
                .scrollDismissesKeyboard(.interactively)
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .searchable(text: $searchText, prompt: Text(L10n.tr("Search garments, brands, tags...", locale: locale)))
            .navigationTitle(L10n.tr("Add Pieces", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Apply", locale: locale)) {
                        let chosen = allItems.filter { selectedIDs.contains($0.id) }
                        onApply(chosen)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func pickerCategoryChip(title: String, category: ClothingCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            HapticEngine.selection()
            selectedCategory = category
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                )
        }
        .buttonStyle(.plain)
    }
}
