import SwiftData
import SwiftUI

public struct ScriptEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences

    public let existingScript: TeleprompterScript?
    public let initialDraft: ImportedScriptDraft?
    public let onSaved: (TeleprompterScript) -> Void

    @State private var titleText: String = ""
    @State private var bodyText: String = ""
    @State private var category: ScriptCategory = .youtubeVideo
    @State private var targetWPM: Double = AppConstants.defaultWPM
    @State private var fontSize: Double = AppConstants.defaultFontSize
    @State private var countdown: CountdownDurationOption = .three
    @State private var isPinned: Bool = false

    public init(
        existingScript: TeleprompterScript?,
        initialDraft: ImportedScriptDraft?,
        onSaved: @escaping (TeleprompterScript) -> Void
    ) {
        self.existingScript = existingScript
        self.initialDraft = initialDraft
        self.onSaved = onSaved

        if let existingScript {
            _titleText = State(initialValue: existingScript.title)
            _bodyText = State(initialValue: existingScript.bodyText)
            _category = State(initialValue: existingScript.category)
            _targetWPM = State(initialValue: existingScript.targetWPM)
            _fontSize = State(initialValue: existingScript.fontSize)
            _countdown = State(initialValue: existingScript.countdownOption)
            _isPinned = State(initialValue: existingScript.isPinned)
        } else if let initialDraft {
            _titleText = State(initialValue: initialDraft.title)
            _bodyText = State(initialValue: initialDraft.bodyText)
            _category = State(initialValue: .custom)
            _targetWPM = State(initialValue: AppPreferences.shared.defaultWPM)
            _fontSize = State(initialValue: AppPreferences.shared.defaultFontSize)
            _countdown = State(initialValue: AppPreferences.shared.defaultCountdown)
            _isPinned = State(initialValue: false)
        } else {
            _titleText = State(initialValue: "")
            _bodyText = State(initialValue: "")
            _category = State(initialValue: .youtubeVideo)
            _targetWPM = State(initialValue: AppPreferences.shared.defaultWPM)
            _fontSize = State(initialValue: AppPreferences.shared.defaultFontSize)
            _countdown = State(initialValue: AppPreferences.shared.defaultCountdown)
            _isPinned = State(initialValue: false)
        }
    }

    private var liveWordCount: Int {
        VoiceSyncMatcher.tokenize(bodyText).count
    }

    private var estimatedDurationText: String {
        let secs = (Double(max(1, liveWordCount)) / max(AppConstants.minWPM, targetWPM)) * 60.0
        return TeleprompterScript.formatDuration(secs)
    }

    private var canSave: Bool {
        !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Script Details", locale: locale)) {
                    TextField(L10n.tr("Script Title", locale: locale), text: $titleText)

                    Picker(L10n.tr("Category", locale: locale), selection: $category) {
                        ForEach(ScriptCategory.allCases) { item in
                            Text(item.localizedTitle(locale: locale)).tag(item)
                        }
                    }

                    Toggle(L10n.tr("Pin Script to Top & Widget", locale: locale), isOn: $isPinned)
                }

                Section {
                    TextEditor(text: $bodyText)
                        .frame(minHeight: 220)
                        .font(AppTypography.body)

                    HStack(spacing: 8) {
                        cueButton(label: "[PAUSE]")
                        cueButton(label: "[SMILE]")
                        cueButton(label: "[BREATH]")
                        Spacer()
                        Text(
                            L10n.tr(
                                "%lld words · ~%@",
                                locale: locale,
                                arguments: [liveWordCount, estimatedDurationText]
                            )
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                } header: {
                    Text(L10n.tr("Teleprompter Script", locale: locale))
                }

                Section(L10n.tr("Default Pacing", locale: locale)) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Target Pace", locale: locale))
                            Spacer()
                            Button {
                                targetWPM = TeleprompterScript.clampWPM(targetWPM - 1)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(L10n.tr("Decrease Target Pace", locale: locale))

                            Text(String(format: "%.1f WPM", targetWPM))
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .frame(minWidth: 88, alignment: .center)

                            Button {
                                targetWPM = TeleprompterScript.clampWPM(targetWPM + 1)
                            } label: {
                                Image(systemName: "plus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(L10n.tr("Increase Target Pace", locale: locale))
                        }

                        Slider(
                            value: $targetWPM,
                            in: AppConstants.minWPM...AppConstants.maxWPM,
                            step: AppConstants.wpmStep
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Font Size", locale: locale))
                            Spacer()
                            Text("\(Int(fontSize)) pt")
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        Slider(
                            value: $fontSize,
                            in: AppConstants.minFontSize...AppConstants.maxFontSize,
                            step: 1
                        )
                    }

                    Picker(L10n.tr("Countdown", locale: locale), selection: $countdown) {
                        ForEach(CountdownDurationOption.allCases) { option in
                            Text(option.localizedTitle(locale: locale)).tag(option)
                        }
                    }
                }
            }
            .navigationTitle(
                existingScript == nil
                    ? L10n.tr("New Script", locale: locale)
                    : L10n.tr("Edit Script", locale: locale)
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveScript()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
    }

    private func cueButton(label: String) -> some View {
        Button(label) {
            HapticEngine.selection()
            if bodyText.isEmpty || bodyText.hasSuffix("\n") {
                bodyText += "\(label)\n"
            } else {
                bodyText += "\n\(label)\n"
            }
        }
        .font(AppTypography.badge)
        .foregroundStyle(ThemeColors.brandPrimary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
        .buttonStyle(.plain)
    }

    private func saveScript() {
        let trimmedBody = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty else { return }

        if let existingScript {
            existingScript.title = TeleprompterScript.sanitizeTitle(titleText, fallbackCategory: category, locale: locale)
            existingScript.bodyText = trimmedBody
            existingScript.category = category
            existingScript.targetWPM = TeleprompterScript.clampWPM(targetWPM)
            existingScript.fontSize = TeleprompterScript.clampFontSize(fontSize)
            existingScript.countdownOption = countdown
            existingScript.isPinned = isPinned
            existingScript.isDemo = false
            existingScript.updatedAt = Date()
            try? modelContext.save()
            onSaved(existingScript)
        } else {
            let newScript = TeleprompterScript(
                title: titleText,
                bodyText: trimmedBody,
                category: category,
                targetWPM: targetWPM,
                fontSize: fontSize,
                textOpacity: preferences.defaultTextOpacity,
                backgroundOpacity: preferences.defaultBackgroundOpacity,
                horizontalMargin: preferences.defaultHorizontalMargin,
                countdownSeconds: countdown.rawValue,
                isPinned: isPinned,
                isDemo: false
            )
            modelContext.insert(newScript)
            try? modelContext.save()
            onSaved(newScript)
        }
        dismiss()
    }
}
