import AVFoundation
import ImageIO
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Add or Edit Garment sheet with Camera + PhotosPicker EXIF orientation safety,
/// camera permission alert with Open Settings, 1-tap Apple Vision On-Device Background Removal
/// (Original vs Cutout preview), auto-detected dominant color, reliable JSON-backed custom tags,
/// strict localized decimal price parsing, and `@FocusState` keyboard dismissal.
struct AddEditGarmentView: View {
    private enum Field: Hashable {
        case name
        case brand
        case price
        case newTag
        case notes
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]

    let editingItem: ClothingItem?

    // Core garment attributes
    @State private var name: String = ""
    @State private var category: ClothingCategory = .tops
    @State private var accessoryType: AccessoryType = .bags
    @State private var selectedColor: WardrobeColor = .ivory
    @State private var didAutoDetectColor: Bool = false
    @State private var selectedSeasons: Set<Season> = [.allSeason]
    @State private var selectedOccasions: Set<Occasion> = [.casual]
    @State private var customTags: [String] = []
    @State private var newTagText: String = ""
    @State private var brand: String = ""
    @State private var priceText: String = ""
    @State private var wearCount: Int = 0
    @State private var isInLaundry: Bool = false
    @State private var isFavorite: Bool = false
    @State private var notes: String = ""

    // Photo & On-Device Background Removal state
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showCameraPicker = false
    @State private var showCameraDeniedAlert = false
    @State private var originalPhoto: UIImage? = nil
    @State private var cutoutPhoto: UIImage? = nil
    @State private var useCutoutPreview: Bool = true
    @State private var initialUseCutoutPreview: Bool = true
    @State private var didRemoveBackground: Bool = false
    @State private var didModifyPhoto: Bool = false
    @State private var isProcessingImage: Bool = false
    @State private var photoStatusMessage: String? = nil

    // Form validation & delete confirmation
    @State private var validationError: String? = nil
    @State private var showDeleteConfirm = false
    @State private var didPopulateInitialState = false
    @FocusState private var focusedField: Field?

    private var isEditing: Bool { editingItem != nil }

    private var activeCurrencyCode: String {
        if let existing = editingItem, !existing.currencyCode.isEmpty {
            return existing.currencyCode
        }
        return preferences.currencyCode
    }

    private var activePreviewImage: UIImage? {
        if useCutoutPreview, let cutoutPhoto {
            return cutoutPhoto
        }
        return originalPhoto ?? cutoutPhoto
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    photoStageCard

                    if let validationError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(ThemeColors.statusUnworn)
                            Text(validationError)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.statusUnworn)
                                .fixedSize(horizontal: false, vertical: true)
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

                    basicDetailsCard
                    categoryAndAccessoryCard
                    colorCard
                    seasonsAndOccasionsCard
                    customTagsCard
                    brandPriceAndStatusCard

                    if isEditing {
                        Button(role: .destructive) {
                            HapticEngine.warning()
                            showDeleteConfirm = true
                        } label: {
                            Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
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
                isEditing
                    ? L10n.tr("Edit Garment", locale: locale)
                    : L10n.tr("Add Garment", locale: locale)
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
                        saveGarment()
                    }
                    .fontWeight(.semibold)
                    .disabled(isProcessingImage)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        if focusedField == .newTag {
                            appendPendingTag()
                        }
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                populateInitialState()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await handlePickedPhoto(newItem)
                    selectedPhotoItem = nil
                }
            }
            .sheet(isPresented: $showCameraPicker) {
                CameraImagePicker { captured in
                    Task { await processCapturedImage(captured, autoRemoveBackground: true) }
                }
                .ignoresSafeArea()
            }
            .alert(L10n.tr("Camera Access Required", locale: locale), isPresented: $showCameraDeniedAlert) {
                Button(L10n.tr("Open Settings", locale: locale)) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("Enable camera access in iOS Settings to photograph your garments directly.", locale: locale))
            }
            .confirmationDialog(
                L10n.tr("Delete", locale: locale),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    deleteEditingItem()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            }
        }
    }

    // MARK: - Photo & Background Removal Stage

    private var photoStageCard: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ThemeColors.bgSubtle)
                    .frame(height: 220)

                if let image = activePreviewImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 204)
                        .padding(8)
                        .accessibilityLabel(
                            name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? L10n.tr("Garment Photo", locale: locale)
                                : name
                        )
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: category == .accessories ? accessoryType.symbolName : category.symbolName)
                            .font(.largeTitle.weight(.medium))
                            .foregroundStyle(ThemeColors.textTertiary)
                        Text(L10n.tr("On-Device Background Removal", locale: locale))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                if isProcessingImage {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.black.opacity(0.32))
                    VStack(spacing: 8) {
                        ProgressView()
                            .tint(.white)
                            .controlSize(.large)
                        Text(L10n.tr("Processing cutout...", locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .frame(height: 220)

            // Original / Cutout Preview Toggle
            if originalPhoto != nil && cutoutPhoto != nil && didRemoveBackground {
                Picker("", selection: $useCutoutPreview) {
                    Text(L10n.tr("Cutout", locale: locale)).tag(true)
                    Text(L10n.tr("Original", locale: locale)).tag(false)
                }
                .pickerStyle(.segmented)
            }

            if let photoStatusMessage {
                HStack(spacing: 6) {
                    Image(systemName: didRemoveBackground && useCutoutPreview ? "checkmark.seal.fill" : "photo")
                        .font(.caption)
                        .foregroundStyle(didRemoveBackground && useCutoutPreview ? ThemeColors.statusClean : ThemeColors.textSecondary)
                    Text(photoStatusMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
            }

            // Camera + Photo Library + 1-Tap Remove Background Controls
            HStack(spacing: 10) {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle")
                        Text(L10n.tr("Photo Library", locale: locale))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.accentPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.accentTint)
                    )
                }
                .disabled(isProcessingImage)

                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button {
                        HapticEngine.impact(.light)
                        requestCameraAccessAndOpen()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "camera.fill")
                            Text(L10n.tr("Camera", locale: locale))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                    .buttonStyle(ClosetSecondaryButtonStyle())
                    .disabled(isProcessingImage)
                }
            }

            if originalPhoto != nil {
                Button {
                    Task { await runOneTapBackgroundRemoval() }
                } label: {
                    Label(L10n.tr("Remove Background", locale: locale), systemImage: "wand.and.stars")
                }
                .buttonStyle(ClosetPrimaryButtonStyle())
                .disabled(isProcessingImage)
            }
        }
        .closetCard(padding: 14, cornerRadius: 20)
    }

    // MARK: - Basic Details

    private var basicDetailsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Garment Name", locale: locale))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textSecondary)

            TextField(L10n.tr("Garment Name", locale: locale), text: $name)
                .focused($focusedField, equals: .name)
                .submitLabel(.done)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                )
        }
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Category & Accessories Sub-Type

    private var categoryAndAccessoryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Category", locale: locale))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textSecondary)

            FlowLayout(spacing: 8) {
                ForEach(ClothingCategory.allCases) { cat in
                    let isSelected = category == cat
                    Button {
                        HapticEngine.selection()
                        category = cat
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: cat.symbolName)
                                .font(.caption2.weight(.semibold))
                            Text(cat.localizedTitle(locale: locale))
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if category == .accessories {
                Divider().overlay(ThemeColors.hairlineBorder)

                Text(L10n.tr("Accessory Type", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)

                FlowLayout(spacing: 8) {
                    ForEach(AccessoryType.allCases) { acc in
                        let isSelected = accessoryType == acc
                        Button {
                            HapticEngine.selection()
                            accessoryType = acc
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: acc.symbolName)
                                    .font(.caption2.weight(.semibold))
                                Text(acc.localizedTitle(locale: locale))
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(isSelected ? ThemeColors.accentPrimary : ThemeColors.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? ThemeColors.accentTint : ThemeColors.bgSubtle)
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(isSelected ? ThemeColors.accentPrimary : Color.clear, lineWidth: 1.2)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Color Palette Picker

    private var colorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("Color", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                Spacer()
                if didAutoDetectColor {
                    Text(L10n.tr("Auto-detected color", locale: locale))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ThemeColors.accentPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(ThemeColors.accentTint))
                }
            }

            ColorDotPicker(selectedColor: $selectedColor, showsLabel: true)
        }
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Seasons & Occasions

    private var seasonsAndOccasionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("Seasons", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)

                FlowLayout(spacing: 8) {
                    ForEach(Season.allCases) { season in
                        let isSelected = selectedSeasons.contains(season)
                        Button {
                            HapticEngine.selection()
                            toggleSeason(season)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: season.symbolName)
                                    .font(.caption2)
                                Text(season.localizedTitle(locale: locale))
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("Occasions", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)

                FlowLayout(spacing: 8) {
                    ForEach(Occasion.allCases) { occ in
                        let isSelected = selectedOccasions.contains(occ)
                        Button {
                            HapticEngine.selection()
                            if isSelected {
                                selectedOccasions.remove(occ)
                            } else {
                                selectedOccasions.insert(occ)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: occ.symbolName)
                                    .font(.caption2)
                                Text(occ.localizedTitle(locale: locale))
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Custom Tags (Lossless JSON Persistence)

    private var customTagsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("Custom Tags", locale: locale))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textSecondary)

            if !customTags.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(customTags, id: \.self) { tag in
                        HStack(spacing: 5) {
                            Text("#\(tag)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.accentPrimary)
                            Button {
                                HapticEngine.selection()
                                customTags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.accentPrimary.opacity(0.75))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr("Remove %@", locale: locale, arguments: [tag]))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(ThemeColors.accentTint))
                    }
                }
            }

            HStack(spacing: 8) {
                TextField(
                    L10n.tr("Add a tag (e.g. work, linen, gift)", locale: locale),
                    text: $newTagText
                )
                .focused($focusedField, equals: .newTag)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit {
                    appendPendingTag()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                )

                Button(L10n.tr("Add", locale: locale)) {
                    appendPendingTag()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              ? ThemeColors.textTertiary.opacity(0.4)
                              : ThemeColors.accentPrimary)
                )
                .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Brand, Price, Status & Notes

    private var brandPriceAndStatusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("Brand", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    TextField(L10n.tr("Brand", locale: locale), text: $brand)
                        .focused($focusedField, equals: .brand)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(ThemeColors.bgSubtle)
                        )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(L10n.tr("Purchase Price", locale: locale)) (\(CurrencyFormatting.symbol(for: activeCurrencyCode, locale: locale)))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    TextField("0", text: $priceText)
                        .keyboardType(CurrencyFormatting.isZeroDecimalInput(activeCurrencyCode) ? .numberPad : .decimalPad)
                        .focused($focusedField, equals: .price)
                        .monospacedDigit()
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(ThemeColors.bgSubtle)
                        )
                }
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            Toggle(L10n.tr("In Laundry", locale: locale), isOn: $isInLaundry)
                .tint(ThemeColors.statusLaundry)

            Toggle(L10n.tr("Favorites", locale: locale), isOn: $isFavorite)
                .tint(ThemeColors.accentPrimary)

            if isEditing {
                Stepper(value: $wearCount, in: 0...9999) {
                    HStack {
                        Text(L10n.tr("Wear Count", locale: locale))
                        Spacer()
                        Text("\(wearCount)")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }
                }
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("Notes", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                TextField(L10n.tr("Notes", locale: locale), text: $notes, axis: .vertical)
                    .focused($focusedField, equals: .notes)
                    .lineLimit(2...5)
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

    // MARK: - Initial Population & Tag Helpers

    private func populateInitialState() {
        guard !didPopulateInitialState else { return }
        didPopulateInitialState = true

        guard let item = editingItem else { return }
        name = item.name
        category = item.category
        accessoryType = item.accessoryType ?? .bags
        selectedColor = item.wardrobeColor
        selectedSeasons = Set(item.seasons)
        selectedOccasions = Set(item.occasions)
        customTags = item.customTags
        brand = item.brand
        if item.purchasePrice > 0 {
            let digits = CurrencyFormatting.fractionDigits(for: activeCurrencyCode)
            let rounded = CurrencyFormatting.rounded(item.purchasePrice, scale: digits)
            priceText = NSDecimalNumber(decimal: rounded).stringValue
        } else {
            priceText = ""
        }
        wearCount = item.wearCount
        isInLaundry = item.isInLaundry
        isFavorite = item.isFavorite
        notes = item.notes

        let loadedCutout = ClosetImageStorage.shared.loadImage(named: item.imageFilename)
        let loadedOriginal: UIImage?
        if item.originalImageFilename == item.imageFilename {
            loadedOriginal = loadedCutout
        } else {
            loadedOriginal = ClosetImageStorage.shared.loadImage(named: item.originalImageFilename)
        }
        if let loadedCutout {
            cutoutPhoto = loadedCutout
            originalPhoto = loadedOriginal ?? loadedCutout
            didRemoveBackground = (item.imageFilename != nil && item.imageFilename != item.originalImageFilename)
            useCutoutPreview = true
        } else if let loadedOriginal {
            originalPhoto = loadedOriginal
            cutoutPhoto = loadedOriginal
            didRemoveBackground = false
            useCutoutPreview = false
        }
        initialUseCutoutPreview = useCutoutPreview
    }

    private func toggleSeason(_ season: Season) {
        if season == .allSeason {
            selectedSeasons = [.allSeason]
            return
        }
        selectedSeasons.remove(.allSeason)
        if selectedSeasons.contains(season) {
            selectedSeasons.remove(season)
            if selectedSeasons.isEmpty {
                selectedSeasons = [.allSeason]
            }
        } else {
            selectedSeasons.insert(season)
        }
    }

    private func appendPendingTag() {
        let parts = newTagText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return }

        for tag in parts {
            if !customTags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
                customTags.append(tag)
            }
        }
        newTagText = ""
        HapticEngine.selection()
    }

    // MARK: - Camera Permission & Photo / Vision Cutout Pipeline

    private func requestCameraAccessAndOpen() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCameraPicker = true
        case .notDetermined:
            Task { @MainActor in
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                if granted {
                    showCameraPicker = true
                } else {
                    showCameraDeniedAlert = true
                }
            }
        case .denied, .restricted:
            showCameraDeniedAlert = true
        @unknown default:
            showCameraDeniedAlert = true
        }
    }

    private func handlePickedPhoto(_ pickerItem: PhotosPickerItem) async {
        guard !isProcessingImage else { return }
        isProcessingImage = true
        var shouldResetProcessingFlag = true
        defer {
            if shouldResetProcessingFlag {
                isProcessingImage = false
            }
        }

        do {
            guard let data = try await pickerItem.loadTransferable(type: Data.self),
                  let uiImage = GarmentImageService.downsampledUprightImage(from: data, maxDimension: 1200) else {
                photoStatusMessage = L10n.tr("The selected image could not be processed.", locale: locale)
                return
            }
            shouldResetProcessingFlag = false
            await processCapturedImage(uiImage, autoRemoveBackground: true)
        } catch {
            photoStatusMessage = L10n.tr("The selected image could not be processed.", locale: locale)
        }
    }

    private func processCapturedImage(_ rawImage: UIImage, autoRemoveBackground: Bool) async {
        isProcessingImage = true
        photoStatusMessage = nil
        defer { isProcessingImage = false }

        // Delegate to GarmentImageService which maps UIImage.Orientation -> CGImagePropertyOrientation,
        // downscales safely to <= 1200px, removes background on-device, and extracts dominant color.
        let processed = await GarmentImageService.processGarmentPhoto(
            rawImage,
            removeBackground: autoRemoveBackground,
            locale: locale
        )

        originalPhoto = processed.originalImage
        cutoutPhoto = processed.cutoutImage
        didRemoveBackground = processed.didRemoveBackground
        useCutoutPreview = processed.didRemoveBackground
        didModifyPhoto = true
        selectedColor = processed.detectedColor
        didAutoDetectColor = true

        if processed.didRemoveBackground {
            photoStatusMessage = L10n.tr("Background removed on-device", locale: locale)
            HapticEngine.success()
        } else {
            photoStatusMessage = processed.cutoutFailureReason ?? L10n.tr("Using original photo", locale: locale)
        }
    }

    private func runOneTapBackgroundRemoval() async {
        guard !isProcessingImage, let source = originalPhoto else { return }
        await processCapturedImage(source, autoRemoveBackground: true)
    }

    // MARK: - Save & Delete

    private func saveGarment() {
        focusedField = nil
        appendPendingTag()
        validationError = nil

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationError = L10n.tr("Please enter a garment name.", locale: locale)
            HapticEngine.warning()
            return
        }

        let trimmedPrice = priceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedPrice: Decimal
        if trimmedPrice.isEmpty {
            parsedPrice = 0
        } else if let validDecimal = CurrencyFormatting.parseDecimal(
            trimmedPrice,
            currencyCode: activeCurrencyCode,
            locale: locale
        ) {
            parsedPrice = validDecimal
        } else {
            validationError = L10n.tr("Please enter a valid non-negative price.", locale: locale)
            HapticEngine.warning()
            return
        }

        var savedImageFile = editingItem?.imageFilename
        var savedOriginalFile = editingItem?.originalImageFilename
        var savedThumbFile = editingItem?.thumbnailFilename

        do {
            if didModifyPhoto {
                let oldFiles = [savedImageFile, savedOriginalFile, savedThumbFile]
                let chosenDisplay = (useCutoutPreview ? cutoutPhoto : originalPhoto) ?? originalPhoto ?? cutoutPhoto

                if let chosenDisplay {
                    savedImageFile = try ClosetImageStorage.shared.saveImage(chosenDisplay, prefix: "cutout", maxDimension: 1200)
                    savedThumbFile = try ClosetImageStorage.shared.saveThumbnail(from: chosenDisplay, prefix: "thumb", maxDimension: 360)
                }
                if let originalPhoto {
                    savedOriginalFile = try ClosetImageStorage.shared.saveImage(originalPhoto, prefix: "orig", maxDimension: 1200)
                } else {
                    savedOriginalFile = savedImageFile
                }

                for old in oldFiles {
                    if let old, old != savedImageFile && old != savedOriginalFile && old != savedThumbFile {
                        ClosetImageStorage.shared.deleteImage(named: old)
                        GarmentImageMemoryCache.shared.invalidate(filename: old)
                    }
                }
            } else if let existing = editingItem,
                      useCutoutPreview != initialUseCutoutPreview,
                      originalPhoto != nil && cutoutPhoto != nil {
                // User explicitly toggled between existing Original and Cutout without picking a new photo
                if useCutoutPreview, let cutoutPhoto {
                    let newMain = try ClosetImageStorage.shared.saveImage(cutoutPhoto, prefix: "cutout", maxDimension: 1200)
                    let newThumb = try ClosetImageStorage.shared.saveThumbnail(from: cutoutPhoto, prefix: "thumb", maxDimension: 360)
                    if existing.imageFilename != existing.originalImageFilename {
                        ClosetImageStorage.shared.deleteImage(named: existing.imageFilename)
                        GarmentImageMemoryCache.shared.invalidate(filename: existing.imageFilename)
                    }
                    savedImageFile = newMain
                    ClosetImageStorage.shared.deleteImage(named: existing.thumbnailFilename)
                    GarmentImageMemoryCache.shared.invalidate(filename: existing.thumbnailFilename)
                    savedThumbFile = newThumb
                } else if !useCutoutPreview, let originalPhoto {
                    let newThumb = try ClosetImageStorage.shared.saveThumbnail(from: originalPhoto, prefix: "thumb", maxDimension: 360)
                    if let oldCutout = existing.imageFilename, oldCutout != existing.originalImageFilename {
                        ClosetImageStorage.shared.deleteImage(named: oldCutout)
                        GarmentImageMemoryCache.shared.invalidate(filename: oldCutout)
                    }
                    savedImageFile = existing.originalImageFilename ?? existing.imageFilename
                    ClosetImageStorage.shared.deleteImage(named: existing.thumbnailFilename)
                    GarmentImageMemoryCache.shared.invalidate(filename: existing.thumbnailFilename)
                    savedThumbFile = newThumb
                }
            }
        } catch {
            validationError = error.localizedDescription
            HapticEngine.warning()
            return
        }

        let orderedSeasons = Season.allCases.filter { selectedSeasons.contains($0) }
        let orderedOccasions = Occasion.allCases.filter { selectedOccasions.contains($0) }
        let cleanTags = ClothingItem.sanitizedTags(customTags)

        if let existing = editingItem {
            existing.name = trimmedName
            existing.category = category
            existing.accessoryType = (category == .accessories) ? accessoryType : nil
            existing.wardrobeColor = selectedColor
            existing.seasons = orderedSeasons.isEmpty ? [.allSeason] : orderedSeasons
            existing.occasions = orderedOccasions
            existing.customTags = cleanTags
            existing.brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.purchasePrice = parsedPrice
            existing.currencyCode = activeCurrencyCode
            existing.wearCount = max(0, wearCount)
            existing.isInLaundry = isInLaundry
            existing.isFavorite = isFavorite
            existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.imageFilename = savedImageFile
            existing.originalImageFilename = savedOriginalFile
            existing.thumbnailFilename = savedThumbFile
            existing.updatedAt = Date()
        } else {
            let item = ClothingItem(
                name: trimmedName,
                category: category,
                accessoryType: (category == .accessories) ? accessoryType : nil,
                colorName: selectedColor.rawValue,
                colorHex: selectedColor.hex,
                seasons: orderedSeasons.isEmpty ? [.allSeason] : orderedSeasons,
                occasions: orderedOccasions,
                customTags: cleanTags,
                brand: brand,
                purchasePrice: parsedPrice,
                currencyCode: activeCurrencyCode,
                wearCount: 0,
                isInLaundry: isInLaundry,
                isFavorite: isFavorite,
                imageFilename: savedImageFile,
                originalImageFilename: savedOriginalFile,
                thumbnailFilename: savedThumbFile,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            modelContext.insert(item)
        }

        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.success()
        dismiss()
    }

    private func deleteEditingItem() {
        guard let item = editingItem else { return }
        let deletedID = item.id
        ClosetImageStorage.shared.deleteImages(for: item)
        GarmentImageMemoryCache.shared.invalidate(filename: item.imageFilename)
        GarmentImageMemoryCache.shared.invalidate(filename: item.originalImageFilename)
        GarmentImageMemoryCache.shared.invalidate(filename: item.thumbnailFilename)

        for outfit in allOutfits where outfit.itemIDs.contains(deletedID) {
            outfit.itemIDs = outfit.itemIDs.filter { $0 != deletedID }
        }

        modelContext.delete(item)
        try? modelContext.save()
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
