import SwiftData
import SwiftUI

public struct FolderEditorSheetView: View {
    @Environment(\.dismiss) private var dismiss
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
                Section(L10n.tr("Folder Name")) {
                    TextField(L10n.tr("e.g., Tax & Receipts"), text: $name)
                        .focused($isNameFocused)
                }

                Section(L10n.tr("Color")) {
                    HStack(spacing: 14) {
                        ForEach(FolderAppearancePresets.colorHexes, id: \.self) { hex in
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
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L10n.tr("Icon")) {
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
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(folder == nil ? L10n.tr("New Folder") : L10n.tr("Edit Folder"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel")) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save")) {
                        saveFolder()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done")) {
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
