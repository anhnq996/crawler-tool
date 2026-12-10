import SwiftUI
import UIKit

public struct TVKeyboardSheetView: View {
    private enum Field: Hashable {
        case text
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(TVConnectionManager.self) private var connectionManager
    @Environment(TVStoreManager.self) private var storeManager
    @Environment(AppRouter.self) private var router

    @State private var inputText: String = ""
    @State private var statusMessage: String? = nil
    @FocusState private var focusedField: Field?

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !storeManager.canUseKeyboard() {
                        CardSurface {
                            VStack(alignment: .leading, spacing: 10) {
                                Label(L10n.tr("Pro Feature"), systemImage: "sparkles")
                                    .font(AppTypography.sectionHeader)
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                Text(L10n.tr("Fast TV Keyboard & Clipboard Paste unlocks with BeamRemote Pro ($9.99 once)."))
                                    .font(AppTypography.body)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                Button(L10n.tr("Unlock Pro")) {
                                    router.pendingPaywallAfterKeyboardDismiss = true
                                    dismiss()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.tr("Type or Paste Text for TV"))
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.textPrimary)

                        TextField(
                            L10n.tr("Movie title, search query, or password…"),
                            text: $inputText,
                            axis: .vertical
                        )
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .text)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                        )
                    }

                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.impact(.light)
                            if let clipboard = UIPasteboard.general.string, !clipboard.isEmpty {
                                inputText = clipboard
                            } else {
                                statusMessage = L10n.tr("Clipboard is empty.")
                            }
                        } label: {
                            Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(RemoteTactileButtonStyle(cornerRadius: 14))

                        Button {
                            HapticEngine.impact(.light)
                            Task {
                                _ = await connectionManager.send(.deleteText)
                            }
                        } label: {
                            Label(L10n.tr("Backspace"), systemImage: "delete.left")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(RemoteTactileButtonStyle(cornerRadius: 14))
                        .disabled(!storeManager.canUseKeyboard())
                    }
                    .foregroundStyle(ThemeColors.textPrimary)

                    Button {
                        sendCurrentText()
                    } label: {
                        Label(L10n.tr("Send to TV"), systemImage: "paperplane.fill")
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !storeManager.canUseKeyboard())

                    if let statusMessage {
                        Text(statusMessage)
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ThemeColors.appBackground)
            .navigationTitle(L10n.tr("TV Keyboard"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done")) {
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done")) {
                        focusedField = nil
                    }
                }
            }
            .onAppear {
                if storeManager.canUseKeyboard() {
                    focusedField = .text
                }
            }
        }
    }

    private func sendCurrentText() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        HapticEngine.success()
        Task {
            let ok = await connectionManager.send(.sendText(trimmed))
            if ok {
                statusMessage = L10n.tr("Sent \"%@\" to TV.", trimmed)
                inputText = ""
            } else {
                statusMessage = connectionManager.lastErrorMessage ?? L10n.tr("Failed to send text.")
            }
        }
    }
}
