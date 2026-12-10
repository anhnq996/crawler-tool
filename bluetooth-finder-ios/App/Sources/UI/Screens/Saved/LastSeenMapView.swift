import CoreLocation
import MapKit
import SwiftUI

public struct LastSeenMapView: View {
    @Environment(\.locale) private var locale
    public let devices: [SavedBLEDevice]

    @State private var cameraPosition: MapCameraPosition = .automatic

    public init(devices: [SavedBLEDevice]) {
        self.devices = devices
    }

    private var pinnedDevices: [SavedBLEDevice] {
        devices.filter { $0.hasLocationPin }
    }

    public var body: some View {
        if pinnedDevices.isEmpty {
            CardSurface(padding: 16, cornerRadius: 18) {
                VStack(spacing: 8) {
                    Image(systemName: "map.fill")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .accessibilityHidden(true)
                    Text(L10n.tr("No Last-Seen Map Pins Yet", locale: locale))
                        .font(AppTypography.cardTitle)
                    Text(L10n.tr("Open any device and tap Drop Pin to optionally record its last known location on the map. BLE scanning never requires Location.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
        } else {
            Map(position: $cameraPosition) {
                ForEach(pinnedDevices) { device in
                    if let lat = device.lastPinLatitude, let lon = device.lastPinLongitude {
                        Marker(
                            device.name,
                            systemImage: device.category.sfSymbol,
                            coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon)
                        )
                        .tint(ThemeColors.fromHex(device.category.accentColorHex))
                    }
                }
            }
            .mapStyle(.standard)
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
            )
            .onAppear {
                updateRegion()
            }
            .onChange(of: pinnedDevices.count) { _, _ in
                updateRegion()
            }
        }
    }

    private func updateRegion() {
        if pinnedDevices.count == 1,
           let only = pinnedDevices.first,
           let lat = only.lastPinLatitude,
           let lon = only.lastPinLongitude {
            let region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
            )
            cameraPosition = .region(region)
        } else {
            cameraPosition = .automatic
        }
    }
}
