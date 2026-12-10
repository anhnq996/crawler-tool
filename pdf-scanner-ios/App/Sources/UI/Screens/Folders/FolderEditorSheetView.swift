import SwiftData
import SwiftUI

public struct FolderEditorSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext

    public let folder: ScanFolder?
    public let nextSortOrder: Int

    @State private var name: String = ""
    @State private var selectedColorHex: String = FolderAppearancePresets.colorHexes[0]
    @State private var selectedIcon: String = FolderAppearancePresets.iconNames[0]
    @FocusState private var isNameFocused: Bool

    public init(folder: ScanFolder?, nextSortOrder: Int) {
        self.folder = folder
        self.nextSortOrder = nextSortOrder
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Folder Name", locale: locale)) {
                    TextField(L10n.tr("e.g., Tax & Receipts", locale: locale), text: $name)
                        .focused($isNameFocused)
                }

                Section(L10n.tr("Color", locale: locale)) {
                    HStack(spacing: 14) {
                        ForEach(Array(FolderAppearancePresets.colorHexes.enumerated()), id: \.element) { idx, hex in
                            Button {
                                HapticEngine.impact(.light)
                                selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(ThemeColors.fromHex(hex))
                                    .frame(width: 32, height: 32)
                                    .overlay {
                                        if selectedColorHex == hex {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .accessibilityHidden(true)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(colorLabel(for: hex, index: idx))
                            .accessibilityAddTraits(selectedColorHex == hex ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L10n.tr("Icon", locale: locale)) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(FolderAppearancePresets.iconNames, id: \.self) { symbol in
                            let isSelected = selectedIcon == symbol
                            Button {
                                HapticEngine.impact(.light)
                                selectedIcon = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .foregroundStyle(isSelected ? .white : ThemeColors.fromHex(selectedColorHex))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(
                                        isSelected
                                            ? ThemeColors.fromHex(selectedColorHex)
                                            : ThemeColors.fromHex(selectedColorHex).opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(iconLabel(for: symbol))
                            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(folder == nil ? L10n.tr("New Folder", locale: locale) : L10n.tr("Edit Folder", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveFolder()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        isNameFocused = false
                    }
                }
            }
            .onAppear {
                if let folder {
                    name = folder.name
                    selectedColorHex = folder.colorHex
                    selectedIcon = folder.iconName
                } else {
                    isNameFocused = true
                }
            }
        }
    }

    private func colorLabel(for hex: String, index: Int) -> String {
        switch hex.uppercased() {
        case "#1D4ED8": return L10n.tr("Cobalt Blue", locale: locale)
        case "#059669": return L10n.tr("Emerald Green", locale: locale)
        case "#D97706": return L10n.tr("Amber", locale: locale)
        case "#7C3AED": return L10n.tr("Violet", locale: locale)
        case "#DC2626": return L10n.tr("Crimson", locale: locale)
        case "#0F766E": return L10n.tr("Teal", locale: locale)
        default: return L10n.tr("Folder color %d", locale: locale, arguments: [index + 1])
        }
    }

    private func iconLabel(for symbol: String) -> String {
        switch symbol {
        case "folder.fill": return L10n.tr("Folder icon", locale: locale)
        case "briefcase.fill": return L10n.tr("Work briefcase icon", locale: locale)
        case "person.text.rectangle.fill": return L10n.tr("ID card icon", locale: locale)
        case "receipt.fill": return L10n.tr("Receipt icon", locale: locale)
        case "building.columns.fill": return L10n.tr("Finance building icon", locale: locale)
        case "heart.text.square.fill": return L10n.tr("Medical record icon", locale: locale)
        case "graduationcap.fill": return L10n.tr("Education icon", locale: locale)
        case "shield.checkered": return L10n.tr("Vault shield icon", locale: locale)
        default: return symbol
        }
    }

    private func saveFolder() {
        let cleanName = ScanFolder.sanitizeName(name)
        if let folder {
            folder.name = cleanName
            folder.colorHex = selectedColorHex
            folder.iconName = selectedIcon
        } else {
            let newFolder = ScanFolder(
                name: cleanName,
                iconName: selectedIcon,
                colorHex: selectedColorHex,
                sortOrder: nextSortOrder
            )
            modelContext.insert(newFolder)
        }
        try? modelContext.save()
        HapticEngine.success()
        dismiss()
    }
}
