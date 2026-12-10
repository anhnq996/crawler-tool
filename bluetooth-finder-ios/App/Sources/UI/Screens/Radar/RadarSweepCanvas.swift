import SwiftUI

public struct RadarSweepCanvas: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    public let devices: [DiscoveredBLEDevice]
    public let isScanning: Bool

    public init(devices: [DiscoveredBLEDevice], isScanning: Bool) {
        self.devices = devices
        self.isScanning = isScanning
    }

    public var body: some View {
        let shouldAnimate = isScanning && !reduceMotion

        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !shouldAnimate)) { timeline in
            let elapsed = timeline.date.timeIntervalSinceReferenceDate
            let sweepAngleRadians = shouldAnimate ? (elapsed * 1.4).truncatingRemainder(dividingBy: 2.0 * Double.pi) : -0.45

            Canvas { context, size in
                let center = CGPoint(x: size.width / 2.0, y: size.height / 2.0)
                let maxRadius = max(24.0, min(size.width, size.height) / 2.0 - 12.0)

                // Concentric sonar rings
                for step in [0.33, 0.66, 1.0] {
                    let r = maxRadius * step
                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2.0, height: r * 2.0)
                    context.stroke(
                        Path(ellipseIn: rect),
                        with: .color(ThemeColors.brandPrimary.opacity(step == 1.0 ? 0.34 : 0.22)),
                        lineWidth: 1.2
                    )
                }

                // Subtle crosshair lines
                var crosshair = Path()
                crosshair.move(to: CGPoint(x: center.x - maxRadius, y: center.y))
                crosshair.addLine(to: CGPoint(x: center.x + maxRadius, y: center.y))
                crosshair.move(to: CGPoint(x: center.x, y: center.y - maxRadius))
                crosshair.addLine(to: CGPoint(x: center.x, y: center.y + maxRadius))
                context.stroke(crosshair, with: .color(ThemeColors.brandPrimary.opacity(0.14)), lineWidth: 1)

                // Rotating sweep wedge when actively scanning and Reduce Motion is off
                if shouldAnimate {
                    let wedgeSpan = 0.85
                    var wedge = Path()
                    wedge.move(to: center)
                    wedge.addArc(
                        center: center,
                        radius: maxRadius,
                        startAngle: .radians(sweepAngleRadians - wedgeSpan),
                        endAngle: .radians(sweepAngleRadians),
                        clockwise: false
                    )
                    wedge.closeSubpath()

                    context.fill(
                        wedge,
                        with: .radialGradient(
                            Gradient(colors: [
                                ThemeColors.brandPrimary.opacity(0.35),
                                ThemeColors.brandPrimary.opacity(0.05)
                            ]),
                            center: center,
                            startRadius: 4,
                            endRadius: maxRadius
                        )
                    )

                    var ray = Path()
                    ray.move(to: center)
                    ray.addLine(to: CGPoint(
                        x: center.x + cos(sweepAngleRadians) * maxRadius,
                        y: center.y + sin(sweepAngleRadians) * maxRadius
                    ))
                    context.stroke(ray, with: .color(ThemeColors.brandPrimary.opacity(0.75)), lineWidth: 2)
                }

                // Device blips positioned deterministically by UUID angle & proximity radius
                for device in devices.prefix(12) {
                    let normalizedDistance = max(0.14, min(0.92, 1.0 - (device.proximityScore / 105.0)))
                    let r = maxRadius * normalizedDistance
                    let hashInt = abs(device.peripheralUUID.uuidString.hashValue)
                    let angle = Double(hashInt % 360) * (Double.pi / 180.0)
                    let blipPoint = CGPoint(
                        x: center.x + cos(angle) * r,
                        y: center.y + sin(angle) * r
                    )
                    let color = ThemeColors.color(for: device.proximityZone)

                    let haloRect = CGRect(x: blipPoint.x - 9, y: blipPoint.y - 9, width: 18, height: 18)
                    context.fill(Path(ellipseIn: haloRect), with: .color(color.opacity(0.28)))

                    let dotRect = CGRect(x: blipPoint.x - 4.5, y: blipPoint.y - 4.5, width: 9, height: 9)
                    context.fill(Path(ellipseIn: dotRect), with: .color(color))
                }

                // Center origin dot
                let originRect = CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)
                context.fill(Path(ellipseIn: originRect), with: .color(ThemeColors.brandPrimary))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("SignalPing Radar", locale: locale))
        .accessibilityValue(L10n.tr("%d nearby BLE signal(s) detected", locale: locale, arguments: [devices.count]))
    }
}
