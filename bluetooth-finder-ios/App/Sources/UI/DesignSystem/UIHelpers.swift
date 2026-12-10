import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

public enum SignalPingSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    @MainActor
    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        nearbyCount: Int,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        // Always fetch fresh SavedBLEDevices directly from ModelContext to avoid stale @Query snapshots.
        let descriptor = FetchDescriptor<SavedBLEDevice>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        let freshDevices = (try? modelContext?.fetch(descriptor)) ?? []

        // Keep scanners aware of saved devices for Unknown Tracker Watch + TX calibration
        var uuidSet = Set<UUID>()
        var txOverrides: [UUID: Int] = [:]
        for device in freshDevices {
            if let peripheralUUID = device.peripheralUUID {
                uuidSet.insert(peripheralUUID)
                txOverrides[peripheralUUID] = device.txPowerCalibration
            }
        }
        BLEScannerService.shared.updateSavedRegistry(peripheralUUIDs: uuidSet, txOverrides: txOverrides)
        SimulatedBLEScanner.shared.updateSavedRegistry(peripheralUUIDs: uuidSet)

        let pinnedDevice: SavedBLEDevice?
        if let pinnedID = preferences.pinnedDeviceID,
           let matched = freshDevices.first(where: { $0.id == pinnedID }) {
            pinnedDevice = matched
        } else if let fav = freshDevices.first(where: \.isFavorite) {
            pinnedDevice = fav
        } else {
            pinnedDevice = freshDevices.first
        }

        let snapshot = WidgetSnapshot(
            pinnedDevice: pinnedDevice?.toWidgetSummary(),
            savedDeviceCount: freshDevices.count,
            nearbyCount: max(0, nearbyCount),
            isPro: isPro,
            usesMetricUnits: preferences.useMetricUnits,
            updatedAt: Date()
        )

        pendingSyncTask = Task {
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

public struct SignalBarsView: View {
    public let activeBars: Int
    public let tint: Color

    public init(activeBars: Int, tint: Color) {
        self.activeBars = max(0, min(4, activeBars))
        self.tint = tint
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(1...4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(index <= activeBars ? tint : ThemeColors.textSecondary.opacity(0.22))
                    .frame(width: 4, height: CGFloat(4 + index * 3.5))
            }
        }
        .accessibilityHidden(true)
    }
}

public struct ProximityZoneBadge: View {
    @Environment(\.locale) private var locale
    public let zone: ProximityZone

    public init(zone: ProximityZone) {
        self.zone = zone
    }

    public var body: some View {
        let color = ThemeColors.color(for: zone)
        Label(zone.localizedTitle(locale: locale), systemImage: zone.sfSymbol)
            .font(AppTypography.badge)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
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
