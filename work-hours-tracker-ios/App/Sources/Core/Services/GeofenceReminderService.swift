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
    public var coordinateRevision: Int = 0
    public var locationErrorMessage: String? = nil
    public var lastEventMessage: String? = nil

    private let locationManager: CLLocationManager
    private let delegateProxy: LocationDelegateProxy
    private var pendingLocationRequest = false

    public var canMonitorBackgroundGeofences: Bool {
        authorizationStatus == .authorizedAlways
    }

    public var isLocationDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    public init() {
        let manager = CLLocationManager()
        let proxy = LocationDelegateProxy()
        self.locationManager = manager
        self.delegateProxy = proxy
        manager.delegate = proxy
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters

        proxy.onAuthorizationChange = { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.authorizationStatus = status
                if status == .authorizedWhenInUse || status == .authorizedAlways {
                    self.locationErrorMessage = nil
                    if self.pendingLocationRequest {
                        self.pendingLocationRequest = false
                        self.locationManager.requestLocation()
                    }
                } else if status == .denied || status == .restricted {
                    self.pendingLocationRequest = false
                    self.locationErrorMessage = L10n.tr("Location access is disabled. Enable it in Settings to pin your workplace.")
                }
            }
        }
        proxy.onLocationUpdate = { [weak self] coord in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.pendingLocationRequest = false
                self.locationErrorMessage = nil
                self.lastKnownCoordinate = coord
                self.coordinateRevision += 1
            }
        }
        proxy.onLocationError = { [weak self] error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.pendingLocationRequest = false
                self.locationErrorMessage = error.localizedDescription
            }
        }
        proxy.onMonitoringFailed = { [weak self] error in
            Task { @MainActor [weak self] in
                self?.lastEventMessage = L10n.tr("Could not monitor work-site geofence: %@", error.localizedDescription)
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
        if authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }
    }

    /// CoreLocation requires requesting When-In-Use before escalating to Always so iOS displays
    /// the proper two-step system prompt rather than ignoring the Always request.
    public func requestAlwaysPermission() {
        switch authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            locationManager.requestAlwaysAuthorization()
        case .authorizedAlways, .denied, .restricted:
            break
        @unknown default:
            break
        }
    }

    public func requestCurrentLocation() {
        locationErrorMessage = nil
        switch authorizationStatus {
        case .notDetermined:
            pendingLocationRequest = true
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            pendingLocationRequest = false
            locationManager.requestLocation()
        case .denied, .restricted:
            pendingLocationRequest = false
            locationErrorMessage = L10n.tr("Location access is disabled. Enable it in Settings to pin your workplace.")
        @unknown default:
            break
        }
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

    public func scheduleLongShiftReminder(
        jobName: String,
        afterHours: Double,
        enabled: Bool,
        locale: Locale = L10n.activeLocale
    ) {
        let center = UNUserNotificationCenter.current()
        let reminderID = "shiftledger.longshift.reminder"
        center.removePendingNotificationRequests(withIdentifiers: [reminderID])

        guard enabled, afterHours >= 1.0 else { return }

        let content = UNMutableNotificationContent()
        content.title = L10n.tr("Still clocked in at %@?", locale: locale, arguments: [jobName])
        content.body = L10n.tr("Your shift has passed %.0f hours. Open ShiftLedger to clock out or log a break.", locale: locale, arguments: [afterHours])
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
        let locale = L10n.activeLocale
        let parts = regionID.split(separator: "|", maxSplits: 1)
        let jobName = parts.count > 1 ? String(parts[1]) : L10n.tr("Work Site", locale: locale)

        let content = UNMutableNotificationContent()
        if didEnter {
            content.title = L10n.tr("Arrived at %@", locale: locale, arguments: [jobName])
            content.body = L10n.tr("Tap to clock in and start tracking your shift.", locale: locale)
        } else {
            content.title = L10n.tr("Left %@", locale: locale, arguments: [jobName])
            content.body = L10n.tr("Remember to clock out if your shift has ended.", locale: locale)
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
    var onLocationError: ((Error) -> Void)?
    var onMonitoringFailed: ((Error) -> Void)?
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
        onLocationError?(error)
    }

    func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {
        onMonitoringFailed?(error)
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        onRegionEnter?(region.identifier)
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        onRegionExit?(region.identifier)
    }
}
