import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

public enum VaultSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    @MainActor
    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        isLocked: Bool = false,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        // Always fetch fresh documents from ModelContext so mutations never leak stale @Query arrays.
        let descriptor = FetchDescriptor<ScannedDocument>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        let freshDocs = (try? modelContext?.fetch(descriptor)) ?? []

        let totalPages = freshDocs.reduce(0) { $0 + $1.pages.count }
        let indexedOCRPages = freshDocs.reduce(0) { $0 + $1.ocrIndexedPageCount }

        let snapshot = WidgetSnapshot(
            recentDocument: isLocked ? nil : freshDocs.first?.toWidgetSummary(),
            totalDocuments: freshDocs.count,
            totalPages: totalPages,
            indexedOCRPages: indexedOCRPages,
            isPro: isPro,
            isLocked: isLocked,
            updatedAt: Date()
        )

        pendingSyncTask = Task {
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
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
        let validURL = Self.safeWebURL(url)
        let controller = SFSafariViewController(url: validURL)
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
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public enum PasteboardHelper {
    @MainActor
    public static func copy(_ text: String) {
        UIPasteboard.general.string = text
    }
}

public struct OfflineBadgePill: View {
    public let text: String
    public let symbol: String
    public let tint: Color

    public init(
        text: String = L10n.tr("100% Offline"),
        symbol: String = "lock.shield.fill",
        tint: Color = ThemeColors.emeraldOffline
    ) {
        self.text = text
        self.symbol = symbol
        self.tint = tint
    }

    public var body: some View {
        Label(text, systemImage: symbol)
            .font(AppTypography.badge)
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

public struct PageThumbnailView: View {
    public let fileName: String?
    public let filterPreset: ScanFilterPreset
    public let rotationDegrees: Int

    @State private var renderedImage: UIImage? = nil

    public init(
        fileName: String?,
        filterPreset: ScanFilterPreset = .original,
        rotationDegrees: Int = 0
    ) {
        self.fileName = fileName
        self.filterPreset = filterPreset
        self.rotationDegrees = rotationDegrees
    }

    private var renderKey: String {
        "\(fileName ?? "")-\(filterPreset.rawValue)-\(rotationDegrees)"
    }

    public var body: some View {
        Group {
            if let renderedImage {
                Image(uiImage: renderedImage)
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            } else {
                ZStack {
                    ThemeColors.secondarySurface
                    Image(systemName: "doc.text")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .task(id: renderKey) {
            guard let fileName, !fileName.isEmpty else {
                renderedImage = nil
                return
            }
            let preset = filterPreset
            let rot = rotationDegrees
            let output: UIImage? = await Task.detached(priority: .utility) {
                guard let base = DocumentStorageService.shared.loadImage(fileName: fileName) else {
                    return nil
                }
                return DocumentImageProcessor.applyFilter(
                    preset,
                    to: base,
                    rotationDegrees: rot,
                    maxDimension: 420
                )
            }.value
            if !Task.isCancelled {
                renderedImage = output
            }
        }
    }
}

public struct ProcessedPagePreviewView: View {
    public let imageFileName: String
    public let filterPreset: ScanFilterPreset
    public let rotationDegrees: Int
    public let signatureImageFileName: String?
    public let signatureRect: NormalizedRect?

    @State private var renderedImage: UIImage? = nil
    @State private var isRendering = false

    public init(
        imageFileName: String,
        filterPreset: ScanFilterPreset,
        rotationDegrees: Int,
        signatureImageFileName: String? = nil,
        signatureRect: NormalizedRect? = nil
    ) {
        self.imageFileName = imageFileName
        self.filterPreset = filterPreset
        self.rotationDegrees = rotationDegrees
        self.signatureImageFileName = signatureImageFileName
        self.signatureRect = signatureRect
    }

    private var renderKey: String {
        "\(imageFileName)-\(filterPreset.rawValue)-\(rotationDegrees)-\(signatureImageFileName ?? "")-\(signatureRect?.x ?? 0)-\(signatureRect?.y ?? 0)"
    }

    @Environment(\.locale) private var locale

    public var body: some View {
        ZStack {
            if let renderedImage {
                Image(uiImage: renderedImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                    .accessibilityLabel(L10n.tr("Scanned page preview", locale: locale))
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThemeColors.secondarySurface)
                    .aspectRatio(0.707, contentMode: .fit)
                    .overlay {
                        ProgressView()
                    }
            }

            if isRendering && renderedImage != nil {
                ProgressView()
                    .padding(10)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .task(id: renderKey) {
            isRendering = true
            defer { isRendering = false }

            let name = imageFileName
            let preset = filterPreset
            let rot = rotationDegrees
            let sigName = signatureImageFileName
            let sigRect = signatureRect

            let output: UIImage? = await Task.detached(priority: .userInitiated) {
                guard let raw = DocumentStorageService.shared.loadImage(fileName: name) else {
                    return nil
                }
                let filtered = DocumentImageProcessor.applyFilter(
                    preset,
                    to: raw,
                    rotationDegrees: rot,
                    maxDimension: 1800
                )
                if let sigName,
                   let sigImg = DocumentStorageService.shared.loadImage(fileName: sigName),
                   let sigRect {
                    return DocumentImageProcessor.compositeSignature(sigImg, onto: filtered, normalizedRect: sigRect)
                }
                return filtered
            }.value

            if !Task.isCancelled {
                renderedImage = output
            }
        }
    }
}
