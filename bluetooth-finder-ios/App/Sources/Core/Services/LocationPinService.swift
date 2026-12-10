import CoreLocation
import Foundation
import Observation

public struct CapturedPinLocation: Sendable, Hashable {
    public let latitude: Double
    public let longitude: Double
    public let label: String
    public let capturedAt: Date

    public init(
        latitude: Double,
        longitude: Double,
        label: String,
        capturedAt: Date = Date()
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.label = label
        self.capturedAt = capturedAt
    }
}

/// Strictly opt-in single-shot CoreLocation service used ONLY when the user explicitly
/// taps "Drop Last-Seen Pin". Never invoked during app startup or BLE scanning.
@MainActor
@Observable
public final class LocationPinService: NSObject, CLLocationManagerDelegate {
    public static let shared = LocationPinService()

    public var isCapturing: Bool = false
    public var authorizationStatus: CLAuthorizationStatus = .notDetermined
    public var lastErrorMessage: String? = nil

    private var locationManager: CLLocationManager?
    private var pendingContinuation: CheckedContinuation<CapturedPinLocation?, Never>?
    private var timeoutTask: Task<Void, Never>?
    private var activeRequestID: UUID?

    public override init() {
        super.init()
    }

    public func requestCurrentLocationPin() async -> CapturedPinLocation? {
        lastErrorMessage = nil

        if locationManager == nil {
            let manager = CLLocationManager()
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            manager.delegate = self
            locationManager = manager
            authorizationStatus = manager.authorizationStatus
        }

        guard let manager = locationManager else { return nil }
        authorizationStatus = manager.authorizationStatus

        switch authorizationStatus {
        case .denied, .restricted:
            lastErrorMessage = L10n.tr("Location permission is off. Enable When-In-Use Location in iOS Settings to drop map pins.")
            return nil
        default:
            break
        }

        // Cancel any overlapping request cleanly before starting a fresh single-shot request
        finishPending(with: nil)
        let requestToken = UUID()
        activeRequestID = requestToken
        isCapturing = true

        let captured: CapturedPinLocation? = await withCheckedContinuation { continuation in
            self.pendingContinuation = continuation
            self.timeoutTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(10))
                guard let self, !Task.isCancelled, self.activeRequestID == requestToken else { return }
                self.lastErrorMessage = L10n.tr("Could not determine current location in time. Try again outdoors or near a window.")
                self.finishPending(with: nil)
            }

            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }

        isCapturing = false
        return captured
    }

    // MARK: - CLLocationManagerDelegate (nonisolated callbacks -> @MainActor)

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            self?.handleAuthorizationChange(status)
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        let lat = latest.coordinate.latitude
        let lon = latest.coordinate.longitude
        let timestamp = latest.timestamp
        Task { @MainActor [weak self] in
            await self?.handleCoordinateUpdate(latitude: lat, longitude: lon, timestamp: timestamp)
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.lastErrorMessage = message
            self.finishPending(with: nil)
        }
    }

    // MARK: - @MainActor Helpers

    private func handleAuthorizationChange(_ status: CLAuthorizationStatus) {
        authorizationStatus = status
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            if pendingContinuation != nil {
                locationManager?.requestLocation()
            }
        case .denied, .restricted:
            lastErrorMessage = L10n.tr("Location permission was denied. BLE scanning continues working without Location.")
            finishPending(with: nil)
        case .notDetermined:
            break
        @unknown default:
            break
        }
    }

    private func handleCoordinateUpdate(latitude: Double, longitude: Double, timestamp: Date) async {
        guard let requestToken = activeRequestID, pendingContinuation != nil else { return }
        let label = await Self.resolveFriendlyLabel(latitude: latitude, longitude: longitude)
        // Guard against stale async geocoding callbacks after a newer request or timeout finished
        guard activeRequestID == requestToken, pendingContinuation != nil else { return }
        let pin = CapturedPinLocation(
            latitude: latitude,
            longitude: longitude,
            label: label,
            capturedAt: timestamp
        )
        finishPending(with: pin)
    }

    private func finishPending(with result: CapturedPinLocation?) {
        activeRequestID = nil
        timeoutTask?.cancel()
        timeoutTask = nil
        if let continuation = pendingContinuation {
            pendingContinuation = nil
            continuation.resume(returning: result)
        }
        isCapturing = false
    }

    private static func resolveFriendlyLabel(latitude: Double, longitude: Double) async -> String {
        let fallback = String(format: "%.4f, %.4f", latitude, longitude)
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let first = placemarks.first {
                let parts = [first.name, first.locality].compactMap { item -> String? in
                    guard let trimmed = item?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
                        return nil
                    }
                    return trimmed
                }
                if !parts.isEmpty {
                    return parts.joined(separator: " · ")
                }
            }
        } catch {
            // Fully offline-safe fallback to coordinates
            return fallback
        }
        return fallback
    }
}
