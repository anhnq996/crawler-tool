import SwiftData
import SwiftUI

public struct ScriptsLibraryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CLStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\TeleprompterScript.isPinned, order: .reverse), SortDescriptor(\TeleprompterScript.updatedAt, order: .reverse)])
    private var scripts: [TeleprompterScript]

    @State private var searchText: String = ""
    @State private var selectedCategoryFilter: ScriptCategory? = nil
    @State private var editingScript: TeleprompterScript? = nil
    @State private var isCreatingNewScript: Bool = false
    @State private var importedDraft: ImportedScriptDraft? = nil
    @State private var pendingImportedDraft: ImportedScriptDraft? = nil
    @State private var pendingImportError: String? = nil
    @State private var showDocumentPicker: Bool = false
    @State private var shareFileItem: URL? = nil
    @State private var alertMessage: String? = nil

    public init() {}

    private var nonDemoScriptsCount: Int {
        scripts.filter { !$0.isDemo }.count
    }

    private var filteredScripts: [TeleprompterScript] {
        scripts.filter { script in
            if let filter = selectedCategoryFilter, script.category != filter {
                return false
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            return script.title.localizedCaseInsensitiveContains(query)
                || script.bodyText.localizedCaseInsensitiveContains(query)
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        tierBannerCard
                        categoryFilterBar
                        scriptsListSection
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Scripts", locale: locale))
            .searchable(text: $searchText, prompt: L10n.tr("Search scripts or keywords", locale: locale))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        attemptImportScript()
                    } label: {
                        Image(systemName: "doc.badge.plus")
                    }
                    .accessibilityLabel(L10n.tr("Import Script File", locale: locale))

                    Button {
                        HapticEngine.impact(.light)
                        attemptCreateNewScript()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel(L10n.tr("New Script", locale: locale))
                }
            }
            .sheet(isPresented: $isCreatingNewScript, onDismiss: {
                importedDraft = nil
                if router.pendingPaywallAfterSheetDismiss {
                    router.pendingPaywallAfterSheetDismiss = false
                    router.showPaywall = true
                }
            }) {
                ScriptEditorSheet(
                    existingScript: nil,
                    initialDraft: importedDraft,
                    onSaved: { saved in
                        preferences.activeScriptID = saved.id
                        router.selectedScriptID = saved.id
                        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                    }
                )
            }
            .sheet(item: $editingScript) { script in
                ScriptEditorSheet(
                    existingScript: script,
                    initialDraft: nil,
                    onSaved: { saved in
                        preferences.activeScriptID = saved.id
                        router.selectedScriptID = saved.id
                        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                    }
                )
            }
            .sheet(isPresented: $showDocumentPicker, onDismiss: {
                if let draft = pendingImportedDraft {
                    pendingImportedDraft = nil
                    importedDraft = draft
                    isCreatingNewScript = true
                } else if let errorMsg = pendingImportError {
                    pendingImportError = nil
                    alertMessage = errorMsg
                }
            }) {
                DocumentPickerRepresentable(
                    onPickURL: { url in
                        showDocumentPicker = false
                        handlePickedDocument(url)
                    },
                    onCancel: {
                        showDocumentPicker = false
                    }
                )
                .ignoresSafeArea()
            }
            .sheet(isPresented: Binding(
                get: { shareFileItem != nil },
                set: { if !$0 { cleanupShareFile() } }
            )) {
                if let url = shareFileItem {
                    ShareSheet(items: [url])
                }
            }
            .alert(L10n.tr("CueLens", locale: locale), isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private var tierBannerCard: some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.brandPrimary.opacity(0.15))
                        .frame(width: 42, height: 42)
                    Image(systemName: storeManager.isPro ? "sparkles" : "video.fill")
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(
                        storeManager.isPro
                            ? L10n.tr("0 Ads · CueLens Pro Unlimited Scripts", locale: locale)
                            : L10n.tr("0 Ads · HD Video Free · %lld/%lld user scripts", locale: locale, arguments: [nonDemoScriptsCount, AppConstants.freeScriptLimit])
                    )
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)

                    Text(
                        storeManager.isPro
                            ? L10n.tr("Voice Sync, 4K recording, Mirror X/Y, and Bluetooth remotes unlocked.", locale: locale)
                            : L10n.tr("Import .txt, .md, .rtf & .pdf locally or upgrade once for Voice Sync & 4K.", locale: locale)
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(2)
                }

                Spacer(minLength: 0)

                if !storeManager.isPro {
                    Button(L10n.tr("Pro", locale: locale)) {
                        router.showPaywall = true
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(ThemeColors.brandPrimary, in: Capsule())
                }
            }
        }
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                categoryChip(title: L10n.tr("All", locale: locale), isSelected: selectedCategoryFilter == nil) {
                    selectedCategoryFilter = nil
                }
                ForEach(ScriptCategory.allCases) { category in
                    categoryChip(
                        title: category.localizedTitle(locale: locale),
                        isSelected: selectedCategoryFilter == category
                    ) {
                        selectedCategoryFilter = (selectedCategoryFilter == category) ? nil : category
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            Text(title)
                .font(AppTypography.captionBold)
                .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isSelected ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var scriptsListSection: some View {
        Group {
            if filteredScripts.isEmpty {
                CardSurface(padding: 24, cornerRadius: 20) {
                    VStack(spacing: 14) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.largeTitle)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        Text(L10n.tr("No Scripts Found", locale: locale))
                            .font(AppTypography.sectionHeader)
                        Text(L10n.tr("Create a new script, import a .txt, .md, .rtf, or .pdf file from Files, or load sample scripts.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .multilineTextAlignment(.center)

                        HStack(spacing: 10) {
                            Button(L10n.tr("New Script", locale: locale)) {
                                attemptCreateNewScript()
                            }
                            .buttonStyle(.borderedProminent)

                            Button(L10n.tr("Import File", locale: locale)) {
                                attemptImportScript()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(filteredScripts) { script in
                        scriptCard(for: script)
                    }
                }
            }
        }
    }

    private func scriptCard(for script: TeleprompterScript) -> some View {
        let isActive = (router.selectedScriptID ?? preferences.activeScriptID) == script.id

        return CardSurface(
            padding: 16,
            cornerRadius: 18,
            borderColor: isActive ? ThemeColors.brandPrimary.opacity(0.65) : nil
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: script.category.sfSymbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .frame(width: 28, height: 28)
                        .background(ThemeColors.brandPrimary.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(script.title)
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .lineLimit(1)

                            if script.isPinned {
                                Image(systemName: "pin.fill")
                                    .font(.caption2)
                                    .foregroundStyle(ThemeColors.cueAmber)
                            }
                            if script.isDemo {
                                Text(L10n.tr("Sample", locale: locale))
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.brandAccent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(ThemeColors.brandAccent.opacity(0.15), in: Capsule())
                            }
                        }

                        Text(
                            L10n.tr(
                                "%lld words · %@ @ %.0f WPM · %lld takes",
                                locale: locale,
                                arguments: [script.wordCount, script.formattedEstimatedDuration, script.targetWPM, script.takes.count]
                            )
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }

                    Spacer(minLength: 0)

                    Menu {
                        Button {
                            editingScript = script
                        } label: {
                            Label(L10n.tr("Edit Script", locale: locale), systemImage: "pencil")
                        }

                        Button {
                            script.isPinned.toggle()
                            script.updatedAt = Date()
                            try? modelContext.save()
                            CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        } label: {
                            Label(
                                script.isPinned ? L10n.tr("Unpin Script", locale: locale) : L10n.tr("Pin to Top", locale: locale),
                                systemImage: script.isPinned ? "pin.slash" : "pin"
                            )
                        }

                        Button {
                            duplicateScript(script)
                        } label: {
                            Label(L10n.tr("Duplicate", locale: locale), systemImage: "doc.on.doc")
                        }

                        Button {
                            exportScriptMarkdown(script)
                        } label: {
                            Label(L10n.tr("Export Markdown (.md)", locale: locale), systemImage: "square.and.arrow.up")
                        }

                        Divider()

                        Button(role: .destructive) {
                            deleteScript(script)
                        } label: {
                            Label(L10n.tr("Delete Script", locale: locale), systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Text(script.bodyText)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(2)

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.medium)
                        router.launchStudio(for: script.id)
                    } label: {
                        Label(L10n.tr("Launch Prompter", locale: locale), systemImage: "play.circle.fill")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        editingScript = script
                    } label: {
                        Label(L10n.tr("Edit", locale: locale), systemImage: "slider.horizontal.3")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func attemptCreateNewScript() {
        guard storeManager.canCreateScript(currentNonDemoCount: nonDemoScriptsCount) else {
            router.showPaywall = true
            return
        }
        importedDraft = nil
        isCreatingNewScript = true
    }

    private func attemptImportScript() {
        guard storeManager.canCreateScript(currentNonDemoCount: nonDemoScriptsCount) else {
            router.showPaywall = true
            return
        }
        showDocumentPicker = true
    }

    private func handlePickedDocument(_ url: URL) {
        do {
            let draft = try ScriptImportParser.importScript(from: url)
            pendingImportedDraft = draft
        } catch {
            pendingImportError = error.localizedDescription
        }
    }

    private func duplicateScript(_ source: TeleprompterScript) {
        guard storeManager.canCreateScript(currentNonDemoCount: nonDemoScriptsCount) else {
            router.showPaywall = true
            return
        }
        let copy = TeleprompterScript(
            title: L10n.tr("%@ (Copy)", locale: locale, arguments: [source.title]),
            bodyText: source.bodyText,
            category: source.category,
            targetWPM: source.targetWPM,
            fontSize: source.fontSize,
            textOpacity: source.textOpacity,
            backgroundOpacity: source.backgroundOpacity,
            horizontalMargin: source.horizontalMargin,
            focalGuideRatio: source.focalGuideRatio,
            showFocalGuide: source.showFocalGuide,
            mirrorHorizontal: source.mirrorHorizontal,
            mirrorVertical: source.mirrorVertical,
            voiceScrollPreferred: source.voiceScrollPreferred,
            countdownSeconds: source.countdownSeconds,
            isPinned: false,
            isDemo: false
        )
        modelContext.insert(copy)
        try? modelContext.save()
        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    private func exportScriptMarkdown(_ script: TeleprompterScript) {
        cleanupShareFile()
        do {
            shareFileItem = try ScriptBackupService.writeMarkdownFile(script: script)
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func deleteScript(_ script: TeleprompterScript) {
        for take in script.takes {
            take.deleteLocalVideoFile()
        }
        if preferences.activeScriptID == script.id {
            preferences.activeScriptID = nil
        }
        if router.selectedScriptID == script.id {
            router.selectedScriptID = nil
        }
        modelContext.delete(script)
        try? modelContext.save()
        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    @MainActor
    private func cleanupShareFile() {
        if let stale = shareFileItem {
            try? FileManager.default.removeItem(at: stale)
        }
        shareFileItem = nil
    }
}
