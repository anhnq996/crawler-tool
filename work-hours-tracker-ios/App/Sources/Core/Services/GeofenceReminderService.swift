import CoreLocation
import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
public final class GeofenceReminderService {
    public static let shared = GeofenceReminderService()

    public var authorizationStatus: CLAuthorizationStatus = .notDetermined
    public var notificationAuthorizationStatus: UNAuthorizationStatus = .notDetermined
    public var lastKnownCoordinate: CLLocationCoordinate2D? = nil
    public var lastEventMessage: String? = nil

    private let locationManager: CLLocationManager
    private let delegateProxy: LocationDelegateProxy

    public init() {
        let manager = CLLocationManager()
        let proxy = LocationDelegateProxy()
        self.locationManager = manager
        self.delegateProxy = proxy
        manager.delegate = proxy
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters

        proxy.onAuthorizationChange = { [weak self] status in
            Task { @MainActor [weak self] in
                self?.authorizationStatus = status
            }
        }
        proxy.onLocationUpdate = { [weak self] coord in
            Task { @MainActor [weak self] in
                self?.lastKnownCoordinate = coord
            }
        }
        proxy.onRegionEnter = { [weak self] regionID in
            Task { @MainActor [weak self] in
                self?.handleRegionTransition(regionID: regionID, didEnter: true)
            }
        }
        proxy.onRegionExit = { [weak self] regionID in
            Task { @MainActor [weak self] in
                self?.handleRegionTransition(regionID: regionID, didEnter: false)
            }
        }

        self.authorizationStatus = manager.authorizationStatus
    }

    public func refreshPermissionStatus() {
        authorizationStatus = locationManager.authorizationStatus
        Task { @MainActor [weak self] in
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            self?.notificationAuthorizationStatus = settings.authorizationStatus
        }
    }

    public func requestWhenInUsePermission() {
        locationManager.requestWhenInUseAuthorization()
    }

    public func requestAlwaysPermission() {
        locationManager.requestAlwaysAuthorization()
    }

    public func requestCurrentLocation() {
        if authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
            return
        }
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            return
        }
        locationManager.requestLocation()
    }

    public func requestNotificationPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            refreshPermissionStatus()
            return granted
        } catch {
            refreshPermissionStatus()
            return false
        }
    }

    public func syncMonitoredRegions(
        for jobs: [JobProfile],
        isPro: Bool,
        notificationsEnabled: Bool
    ) {
        // Clear existing ShiftLedger regions before registering current active job geofences.
        for existing in locationManager.monitoredRegions where existing.identifier.hasPrefix("shiftledger.job.") {
            locationManager.stopMonitoring(for: existing)
        }

        guard isPro,
              notificationsEnabled,
              CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self),
              authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse else {
            return
        }

        let eligibleJobs = jobs.filter {
            !$0.isArchived && $0.geofenceEnabled && $0.hasValidGeofenceCoordinates
        }.prefix(AppConstants.maxMonitoredGeofenceRegions)

        for job in eligibleJobs {
            guard let lat = job.geofenceLatitude, let lon = job.geofenceLongitude else { continue }
            let clampedRadius = min(
                locationManager.maximumRegionMonitoringDistance,
                max(AppConstants.minGeofenceRadiusMeters, job.geofenceRadiusMeters)
            )
            let region = CLCircularRegion(
                center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                radius: clampedRadius,
                identifier: regionIdentifier(for: job)
            )
            region.notifyOnEntry = true
            region.notifyOnExit = true
            locationManager.startMonitoring(for: region)
        }
    }

    public func scheduleLongShiftReminder(jobName: String, afterHours: Double, enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        let reminderID = "shiftledger.longshift.reminder"
        center.removePendingNotificationRequests(withIdentifiers: [reminderID])

        guard enabled, afterHours >= 1.0 else { return }

        let content = UNMutableNotificationContent()
        content.title = L10n.tr("Still clocked in at %@?", jobName)
        content.body = L10n.tr("Your shift has passed %.0f hours. Open ShiftLedger to clock out or log a break.", afterHours)
        content.sound = .default
        content.userInfo = ["deepLink": AppConstants.deepLinkClockURL.absoluteString]

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(60.0, afterHours * 3600.0),
            repeats: false
        )
        let request = UNNotificationRequest(identifier: reminderID, content: content, trigger: trigger)
        center.add(request)
    }

    public func cancelLongShiftReminder() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["shiftledger.longshift.reminder"])
    }

    public func geocodeAddress(_ query: String) async throws -> (coordinate: CLLocationCoordinate2D, title: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NSError(domain: "ShiftLedgerGeocode", code: 1, userInfo: [
                NSLocalizedDescriptionKey: L10n.tr("Enter an address or place name to search.")
            ])
        }
        let geocoder = CLGeocoder()
        let placemarks = try await geocoder.geocodeAddressString(trimmed)
        guard let first = placemarks.first, let location = first.location else {
            throw NSError(domain: "ShiftLedgerGeocode", code: 2, userInfo: [
                NSLocalizedDescriptionKey: L10n.tr("Could not find coordinates for that address.")
            ])
        }
        let components = [first.name, first.locality, first.administrativeArea]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        let displayTitle = components.isEmpty ? trimmed : components.joined(separator: ", ")
        return (location.coordinate, displayTitle)
    }

    private func regionIdentifier(for job: JobProfile) -> String {
        let safeName = job.name.replacingOccurrences(of: "|", with: " ")
        return "shiftledger.job.\(job.id.uuidString)|\(safeName)"
    }

    private func handleRegionTransition(regionID: String, didEnter: Bool) {
        guard regionID.hasPrefix("shiftledger.job.") else { return }
        let parts = regionID.split(separator: "|", maxSplits: 1)
        let jobName = parts.count > 1 ? String(parts[1]) : L10n.tr("Work Site")

        let content = UNMutableNotificationContent()
        if didEnter {
            content.title = L10n.tr("Arrived at %@", jobName)
            content.body = L10n.tr("Tap to clock in and start tracking your shift.")
        } else {
            content.title = L10n.tr("Left %@", jobName)
            content.body = L10n.tr("Remember to clock out if your shift has ended.")
        }
        content.sound = .default
        content.userInfo = ["deepLink": AppConstants.deepLinkClockURL.absoluteString]

        let request = UNNotificationRequest(
            identifier: "shiftledger.geofence.\(UUID().uuidString)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request)
        lastEventMessage = content.title
    }
}

private final class LocationDelegateProxy: NSObject, CLLocationManagerDelegate {
    var onAuthorizationChange: ((CLAuthorizationStatus) -> Void)?
    var onLocationUpdate: ((CLLocationCoordinate2D) -> Void)?
    var onRegionEnter: ((String) -> Void)?
    var onRegionExit: ((String) -> Void)?

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onAuthorizationChange?(manager.authorizationStatus)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let coord = locations.last?.coordinate {
            onLocationUpdate?(coord)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Non-fatal single-shot location lookup failure; geofence monitoring remains unaffected.
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        onRegionEnter?(region.identifier)
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        onRegionExit?(region.identifier)
    }
}
