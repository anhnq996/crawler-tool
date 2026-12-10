import SwiftUI
import UIKit

private struct SignatureStroke: Identifiable {
    let id = UUID()
    var points: [CGPoint]
}

private enum SignatureInkColor: String, CaseIterable, Identifiable {
    case black
    case cobalt
    case navy

    var id: String { rawValue }

    var uiColor: UIColor {
        UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            switch self {
            case .black:
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
            case .cobalt:
                return highContrast
                    ? UIColor(red: 0.08, green: 0.24, blue: 0.69, alpha: 1.0)
                    : UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1.0)
            case .navy:
                return highContrast
                    ? UIColor(red: 0.04, green: 0.10, blue: 0.28, alpha: 1.0)
                    : UIColor(red: 0.07, green: 0.16, blue: 0.38, alpha: 1.0)
            }
        }
    }

    var color: Color {
        Color(uiColor: uiColor)
    }

    func accessibilityName(locale: Locale) -> String {
        switch self {
        case .black: return L10n.tr("Black ink", locale: locale)
        case .cobalt: return L10n.tr("Cobalt ink", locale: locale)
        case .navy: return L10n.tr("Navy ink", locale: locale)
        }
    }
}

public struct SignaturePadSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences

    public let hasExistingSignatureOnPage: Bool
    public let onApplySignature: @MainActor (String, NormalizedRect) -> Void
    public let onRemoveSignature: @MainActor () -> Void

    @State private var strokes: [SignatureStroke] = []
    @State private var currentStroke: [CGPoint] = []
    @State private var canvasSize: CGSize = CGSize(width: 340, height: 190)
    @State private var selectedInk: SignatureInkColor = .black
    @State private var selectedPlacement: SignaturePlacement = .bottomRight
    @State private var saveAsReusable = true
    @State private var errorMessage: String? = nil

    public init(
        hasExistingSignatureOnPage: Bool,
        onApplySignature: @escaping @MainActor (String, NormalizedRect) -> Void,
        onRemoveSignature: @escaping @MainActor () -> Void
    ) {
        self.hasExistingSignatureOnPage = hasExistingSignatureOnPage
        self.onApplySignature = onApplySignature
        self.onRemoveSignature = onRemoveSignature
    }

    private var hasDrawing: Bool {
        !strokes.isEmpty || !currentStroke.isEmpty
    }

    private var hasReusableSavedSignature: Bool {
        guard let fileName = preferences.savedSignatureFileName else { return false }
        return DocumentStorageService.shared.fileExists(fileName: fileName)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L10n.tr("Draw Your Signature", locale: locale))
                            .font(AppTypography.sectionHeader)
                        Spacer()
                        HStack(spacing: 10) {
                            ForEach(SignatureInkColor.allCases) { ink in
                                Button {
                                    selectedInk = ink
                                } label: {
                                    Circle()
                                        .fill(ink.color)
                                        .frame(width: 24, height: 24)
                                        .overlay {
                                            if selectedInk == ink {
                                                Circle()
                                                    .strokeBorder(.white, lineWidth: 2)
                                                    .padding(2)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(ink.accessibilityName(locale: locale))
                                .accessibilityAddTraits(selectedInk == ink ? [.isSelected] : [])
                            }
                        }
                    }

                    GeometryReader { geo in
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.white)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1.5)
                                )

                            VStack {
                                Spacer()
                                Rectangle()
                                    .fill(Color.gray.opacity(0.28))
                                    .frame(height: 1)
                                    .padding(.horizontal, 24)
                                    .padding(.bottom, 34)
                            }

                            if !hasDrawing {
                                Text(L10n.tr("Sign above the line", locale: locale))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(.gray.opacity(0.65))
                            }

                            Canvas { context, _ in
                                for stroke in strokes {
                                    drawStroke(stroke.points, in: &context)
                                }
                                if !currentStroke.isEmpty {
                                    drawStroke(currentStroke, in: &context)
                                }
                            }
                            .accessibilityLabel(L10n.tr("Signature drawing canvas", locale: locale))
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let clamped = CGPoint(
                                            x: max(0, min(geo.size.width, value.location.x)),
                                            y: max(0, min(geo.size.height, value.location.y))
                                        )
                                        currentStroke.append(clamped)
                                    }
                                    .onEnded { _ in
                                        if !currentStroke.isEmpty {
                                            strokes.append(SignatureStroke(points: currentStroke))
                                            currentStroke = []
                                        }
                                    }
                            )
                        }
                        .onAppear {
                            canvasSize = geo.size
                        }
                        .onChange(of: geo.size) { _, newSize in
                            canvasSize = newSize
                        }
                    }
                    .frame(height: 200)

                    HStack {
                        Button(L10n.tr("Undo", locale: locale)) {
                            if !strokes.isEmpty {
                                strokes.removeLast()
                            }
                        }
                        .disabled(strokes.isEmpty)

                        Spacer()

                        Button(L10n.tr("Clear", locale: locale), role: .destructive) {
                            strokes.removeAll()
                            currentStroke.removeAll()
                        }
                        .disabled(!hasDrawing)
                    }
                    .font(AppTypography.caption)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr("Stamp Placement on Page", locale: locale))
                        .font(AppTypography.cardTitle)
                    Picker(L10n.tr("Placement", locale: locale), selection: $selectedPlacement) {
                        ForEach(SignaturePlacement.allCases) { placement in
                            Text(placement.localizedTitle(locale: locale)).tag(placement)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Toggle(L10n.tr("Save signature for reuse on other documents", locale: locale), isOn: $saveAsReusable)
                    .font(AppTypography.caption)

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.crimsonAlert)
                }

                VStack(spacing: 10) {
                    Button {
                        applyDrawnSignature()
                    } label: {
                        Text(L10n.tr("Apply Signature Stamp", locale: locale))
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                hasDrawing ? ThemeColors.brandPrimary : Color.gray.opacity(0.4),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                    }
                    .disabled(!hasDrawing)

                    if hasReusableSavedSignature, let savedName = preferences.savedSignatureFileName {
                        Button {
                            HapticEngine.success()
                            onApplySignature(savedName, selectedPlacement.normalizedRect)
                            dismiss()
                        } label: {
                            Label(L10n.tr("Reuse Saved Signature", locale: locale), systemImage: "signature")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.brandPrimary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    if hasExistingSignatureOnPage {
                        Button(role: .destructive) {
                            onRemoveSignature()
                            dismiss()
                        } label: {
                            Text(L10n.tr("Remove Stamp from This Page", locale: locale))
                                .font(AppTypography.caption)
                        }
                        .padding(.top, 4)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(ThemeColors.appBackground.ignoresSafeArea())
            .navigationTitle(L10n.tr("Signature Stamp", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func drawStroke(_ points: [CGPoint], in context: inout GraphicsContext) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: first)
        if points.count == 1 {
            path.addLine(to: CGPoint(x: first.x + 0.5, y: first.y + 0.5))
        } else {
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
        }
        context.stroke(
            path,
            with: .color(selectedInk.color),
            style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round)
        )
    }

    private func applyDrawnSignature() {
        let width = max(240, canvasSize.width)
        let height = max(140, canvasSize.height)
        let renderSize = CGSize(width: width * 2.0, height: height * 2.0)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: renderSize, format: format)
        let signatureImage = renderer.image { _ in
            selectedInk.uiColor.setStroke()
            for stroke in strokes {
                guard let first = stroke.points.first else { continue }
                let bezier = UIBezierPath()
                bezier.lineWidth = 6.8
                bezier.lineCapStyle = .round
                bezier.lineJoinStyle = .round
                bezier.move(to: CGPoint(x: first.x * 2.0, y: first.y * 2.0))
                if stroke.points.count == 1 {
                    bezier.addLine(to: CGPoint(x: first.x * 2.0 + 1.0, y: first.y * 2.0 + 1.0))
                } else {
                    for pt in stroke.points.dropFirst() {
                        bezier.addLine(to: CGPoint(x: pt.x * 2.0, y: pt.y * 2.0))
                    }
                }
                bezier.stroke()
            }
        }

        do {
            let fileName = try DocumentStorageService.shared.saveSignatureImage(signatureImage)
            if saveAsReusable {
                preferences.savedSignatureFileName = fileName
            }
            HapticEngine.success()
            onApplySignature(fileName, selectedPlacement.normalizedRect)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
