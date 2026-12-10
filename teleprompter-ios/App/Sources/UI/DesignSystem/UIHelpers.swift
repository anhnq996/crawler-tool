import SafariServices
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WidgetKit

@MainActor
public enum CLSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        let scriptDescriptor = FetchDescriptor<TeleprompterScript>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        let freshScripts = (try? modelContext?.fetch(scriptDescriptor)) ?? []

        let takeDescriptor = FetchDescriptor<RecordingTake>()
        let freshTakes = (try? modelContext?.fetch(takeDescriptor)) ?? []

        let activeScript: TeleprompterScript?
        if let activeID = preferences.activeScriptID,
           let matched = freshScripts.first(where: { $0.id == activeID }) {
            activeScript = matched
        } else {
            activeScript = freshScripts.first(where: \.isPinned) ?? freshScripts.first
        }

        let snapshot = WidgetSnapshot(
            activeScript: activeScript?.toWidgetSummary(),
            totalScriptsCount: freshScripts.count,
            totalTakesCount: freshTakes.count,
            defaultWPM: preferences.defaultWPM,
            preferredScrollMode: (activeScript?.voiceScrollPreferred == true && isPro) ? .voiceSync : .constantWPM,
            isPro: isPro,
            updatedAt: Date()
        )

        pendingSyncTask = Task {
            guard !Task.isCancelled else { return }
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

public struct DocumentPickerRepresentable: UIViewControllerRepresentable {
    public let contentTypes: [UTType]
    public let onPickURL: (URL) -> Void
    public let onCancel: () -> Void

    public static var scriptContentTypes: [UTType] {
        var types: [UTType] = [.plainText, .rtf, .pdf]
        if let mdType = UTType(filenameExtension: "md") {
            types.append(mdType)
        }
        return types
    }

    public init(
        contentTypes: [UTType] = DocumentPickerRepresentable.scriptContentTypes,
        onPickURL: @escaping (URL) -> Void,
        onCancel: @escaping () -> Void = {}
    ) {
        self.contentTypes = contentTypes
        self.onPickURL = onPickURL
        self.onCancel = onCancel
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onPickURL: onPickURL, onCancel: onCancel)
    }

    public func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let controller = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: false)
        controller.allowsMultipleSelection = false
        controller.delegate = context.coordinator
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    public final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPickURL: (URL) -> Void
        private let onCancel: () -> Void

        init(onPickURL: @escaping (URL) -> Void, onCancel: @escaping () -> Void) {
            self.onPickURL = onPickURL
            self.onCancel = onCancel
        }

        public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPickURL(url)
        }

        public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCancel()
        }
    }
}

public enum RemoteShortcutAction: Sendable {
    case togglePlayPause
    case increaseWPM
    case decreaseWPM
    case nudgeForward
    case nudgeBackward
    case toggleRecord
    case toggleMirror
    case toggleVoiceSync
    case restartScript
}

public struct RemoteKeyCommandBridge: UIViewControllerRepresentable {
    public let isEnabled: Bool
    public let onAction: (RemoteShortcutAction) -> Void

    public init(isEnabled: Bool, onAction: @escaping (RemoteShortcutAction) -> Void) {
        self.isEnabled = isEnabled
        self.onAction = onAction
    }

    public func makeUIViewController(context: Context) -> RemoteKeyListenerController {
        let controller = RemoteKeyListenerController()
        controller.isEnabled = isEnabled
        controller.onAction = onAction
        return controller
    }

    public func updateUIViewController(_ uiViewController: RemoteKeyListenerController, context: Context) {
        uiViewController.isEnabled = isEnabled
        uiViewController.onAction = onAction
        uiViewController.refreshFirstResponderState()
    }
}

public final class RemoteKeyListenerController: UIViewController {
    public var isEnabled: Bool = false
    public var onAction: ((RemoteShortcutAction) -> Void)?

    public override var canBecomeFirstResponder: Bool {
        isEnabled
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        refreshFirstResponderState()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isFirstResponder {
            resignFirstResponder()
        }
    }

    public func refreshFirstResponderState() {
        if isEnabled {
            if view.window != nil && !isFirstResponder {
                becomeFirstResponder()
            }
        } else if isFirstResponder {
            resignFirstResponder()
        }
    }

    public override var keyCommands: [UIKeyCommand]? {
        guard isEnabled else { return [] }
        let inputs = [
            " ",
            "\r",
            UIKeyCommand.inputUpArrow,
            UIKeyCommand.inputDownArrow,
            UIKeyCommand.inputLeftArrow,
            UIKeyCommand.inputRightArrow,
            UIKeyCommand.inputPageUp,
            UIKeyCommand.inputPageDown,
            "=",
            "+",
            "-",
            "r",
            "m",
            "v"
        ]
        return inputs.map { input in
            let command = UIKeyCommand(
                input: input,
                modifierFlags: [],
                action: #selector(handleKeyCommand(_:))
            )
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    @objc private func handleKeyCommand(_ sender: UIKeyCommand) {
        guard isEnabled, let input = sender.input else { return }
        switch input {
        case " ":
            onAction?(.togglePlayPause)
        case "\r":
            onAction?(.restartScript)
        case UIKeyCommand.inputUpArrow, "=", "+":
            onAction?(.increaseWPM)
        case UIKeyCommand.inputDownArrow, "-":
            onAction?(.decreaseWPM)
        case UIKeyCommand.inputRightArrow, UIKeyCommand.inputPageDown:
            onAction?(.nudgeForward)
        case UIKeyCommand.inputLeftArrow, UIKeyCommand.inputPageUp:
            onAction?(.nudgeBackward)
        case "r":
            onAction?(.toggleRecord)
        case "m":
            onAction?(.toggleMirror)
        case "v":
            onAction?(.toggleVoiceSync)
        default:
            break
        }
    }
}

@MainActor
public enum OrientationLockHelper {
    public static func apply(_ lock: StudioOrientationLock) {
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first else {
            return
        }

        let mask: UIInterfaceOrientationMask
        switch lock {
        case .unlocked:
            mask = .allButUpsideDown
        case .portrait:
            mask = .portrait
        case .landscape:
            mask = .landscape
        }

        let preferences = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mask)
        windowScene.requestGeometryUpdate(preferences) { _ in }
    }

    public static func currentVideoRotationAngle(for lock: StudioOrientationLock) -> CGFloat {
        switch lock {
        case .portrait:
            return 90
        case .landscape:
            guard let windowScene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first else {
                return 0
            }
            switch windowScene.interfaceOrientation {
            case .landscapeLeft: return 180
            case .landscapeRight: return 0
            default: return 0
            }
        case .unlocked:
            guard let windowScene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first else {
                return 90
            }
            switch windowScene.interfaceOrientation {
            case .portrait: return 90
            case .portraitUpsideDown: return 270
            case .landscapeLeft: return 180
            case .landscapeRight: return 0
            default: return 90
            }
        }
    }
}

public struct SafariView: UIViewControllerRepresentable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func safeWebURL(_ candidate: URL?) -> URL {
        guard let candidate,
              let scheme = candidate.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = candidate.host,
              !host.isEmpty else {
            return AppConstants.privacyPolicyURL
        }
        return candidate
    }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: Self.safeWebURL(url))
        controller.dismissButtonStyle = .done
        return controller
    }

    public func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]

    public init(items: [Any]) {
        self.items = items
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.permittedArrowDirections = []
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
