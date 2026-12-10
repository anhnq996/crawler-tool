import AVFoundation
import SwiftUI
import UIKit

public struct CameraPreviewRepresentable: UIViewRepresentable {
    public let session: AVCaptureSession
    public let rotationAngle: CGFloat

    public init(session: AVCaptureSession, rotationAngle: CGFloat) {
        self.session = session
        self.rotationAngle = rotationAngle
    }

    public func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        updateConnection(view.previewLayer)
        return view
    }

    public func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        updateConnection(uiView.previewLayer)
    }

    private func updateConnection(_ layer: AVCaptureVideoPreviewLayer) {
        guard let connection = layer.connection else { return }
        if connection.isVideoRotationAngleSupported(rotationAngle) {
            connection.videoRotationAngle = rotationAngle
        }
    }
}

public final class PreviewContainerView: UIView {
    public override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    public var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

public struct StudioDemoCameraBackdrop: View {
    @Environment(\.locale) private var locale
    public let isRecording: Bool
    public let cameraPosition: CameraLensPosition
    public let resolution: VideoResolutionPreset

    public init(
        isRecording: Bool,
        cameraPosition: CameraLensPosition,
        resolution: VideoResolutionPreset
    ) {
        self.isRecording = isRecording
        self.cameraPosition = cameraPosition
        self.resolution = resolution
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.047, green: 0.067, blue: 0.125),
                        Color(red: 0.086, green: 0.125, blue: 0.220),
                        Color(red: 0.035, green: 0.051, blue: 0.094)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Soft studio key-light vignette
                RadialGradient(
                    colors: [
                        ThemeColors.brandPrimary.opacity(0.22),
                        ThemeColors.brandAccent.opacity(0.08),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 20,
                    endRadius: max(geo.size.width, geo.size.height) * 0.65
                )

                // Rule-of-thirds framing grid
                Path { path in
                    let w = geo.size.width
                    let h = geo.size.height
                    for i in 1...2 {
                        let x = w * CGFloat(i) / 3.0
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: h))
                        let y = h * CGFloat(i) / 3.0
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: w, y: y))
                    }
                }
                .stroke(Color.white.opacity(0.07), lineWidth: 1)

                // Center framing silhouette & lens marker
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: cameraPosition == .front ? "person.crop.circle" : "camera.viewfinder")
                        .font(.largeTitle.weight(.ultraLight))
                        .imageScale(.large)
                        .foregroundStyle(Color.white.opacity(0.18))

                    Text(
                        L10n.tr(
                            "Studio Demo Camera · %@ · %@",
                            locale: locale,
                            arguments: [cameraPosition.localizedTitle(locale: locale), resolution.badgeLabel]
                        )
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.45))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.32), in: Capsule())

                    Spacer()
                }

                // Viewfinder corner brackets
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(
                        isRecording ? ThemeColors.recordCrimson.opacity(0.55) : Color.white.opacity(0.14),
                        lineWidth: isRecording ? 2 : 1
                    )
                    .padding(14)
            }
        }
    }
}
