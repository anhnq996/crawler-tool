import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

public struct NoiseSamplePointBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let sessionID: UUID
    public let timestamp: Date
    public let elapsedSeconds: Double
    public let decibelValue: Double
    public let peakDecibelValue: Double
    public let weightingRaw: String
    public let isExceedance: Bool

    public init(from point: NoiseSamplePoint) {
        self.id = point.id
        self.sessionID = point.sessionID
        self.timestamp = point.timestamp
        self.elapsedSeconds = point.elapsedSeconds
        self.decibelValue = point.decibelValue
        self.peakDecibelValue = point.peakDecibelValue
        self.weightingRaw = point.weightingRaw
        self.isExceedance = point.isExceedance
    }

    public init(
        id: UUID,
        sessionID: UUID,
        timestamp: Date,
        elapsedSeconds: Double,
        decibelValue: Double,
        peakDecibelValue: Double,
        weightingRaw: String,
        isExceedance: Bool
    ) {
        self.id = id
        self.sessionID = sessionID
        self.timestamp = timestamp
        self.elapsedSeconds = elapsedSeconds
        self.decibelValue = decibelValue
        self.peakDecibelValue = peakDecibelValue
        self.weightingRaw = weightingRaw
        self.isExceedance = isExceedance
    }
}

public struct NoiseSessionBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let locationLabel: String
    public let presetRaw: String
    public let weightingRaw: String
    public let responseSpeedRaw: String
    public let startedAt: Date
    public let endedAt: Date
    public let durationSeconds: Double
    public let minDB: Double
    public let avgDB: Double
    public let maxDB: Double
    public let laeqDB: Double
    public let calibrationOffsetDB: Double
    public let thresholdDB: Double
    public let exceedanceCount: Int
    public let nioshDosePercent: Double
    public let oshaDosePercent: Double
    public let isDemo: Bool
    public let notes: String
    public let samples: [NoiseSamplePointBackupDTO]

    public init(from session: NoiseSession) {
        self.id = session.id
        self.title = session.title
        self.locationLabel = session.locationLabel
        self.presetRaw = session.presetRaw
        self.weightingRaw = session.weightingRaw
        self.responseSpeedRaw = session.responseSpeedRaw
        self.startedAt = session.startedAt
        self.endedAt = session.endedAt
        self.durationSeconds = session.durationSeconds
        self.minDB = session.minDB
        self.avgDB = session.avgDB
        self.maxDB = session.maxDB
        self.laeqDB = session.laeqDB
        self.calibrationOffsetDB = session.calibrationOffsetDB
        self.thresholdDB = session.thresholdDB
        self.exceedanceCount = session.exceedanceCount
        self.nioshDosePercent = session.nioshDosePercent
        self.oshaDosePercent = session.oshaDosePercent
        self.isDemo = session.isDemo
        self.notes = session.notes
        self.samples = session.sortedSamplePoints.map(NoiseSamplePointBackupDTO.init(from:))
    }

    public init(
        id: UUID,
        title: String,
        locationLabel: String = "",
        presetRaw: String = AcousticEnvironmentPreset.custom.rawValue,
        weightingRaw: String = FrequencyWeighting.aWeighted.rawValue,
        responseSpeedRaw: String = MeterResponseSpeed.fast.rawValue,
        startedAt: Date,
        endedAt: Date,
        durationSeconds: Double,
        minDB: Double,
        avgDB: Double,
        maxDB: Double,
        laeqDB: Double,
        calibrationOffsetDB: Double = 0,
        thresholdDB: Double = 60,
        exceedanceCount: Int = 0,
        nioshDosePercent: Double = 0,
        oshaDosePercent: Double = 0,
        isDemo: Bool = false,
        notes: String = "",
        samples: [NoiseSamplePointBackupDTO] = []
    ) {
        self.id = id
        self.title = title
        self.locationLabel = locationLabel
        self.presetRaw = presetRaw
        self.weightingRaw = weightingRaw
        self.responseSpeedRaw = responseSpeedRaw
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.minDB = minDB
        self.avgDB = avgDB
        self.maxDB = maxDB
        self.laeqDB = laeqDB
        self.calibrationOffsetDB = calibrationOffsetDB
        self.thresholdDB = thresholdDB
        self.exceedanceCount = exceedanceCount
        self.nioshDosePercent = nioshDosePercent
        self.oshaDosePercent = oshaDosePercent
        self.isDemo = isDemo
        self.notes = notes
        self.samples = samples
    }
}

public struct DecibelLabBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let sessionCount: Int
    public let sessions: [NoiseSessionBackupDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        sessions: [NoiseSessionBackupDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.sessionCount = sessions.count
        self.sessions = sessions
    }
}

public struct DecodedNoiseBackup: Hashable, Sendable {
    public let exportedAt: Date
    public let sessions: [NoiseSessionBackupDTO]

    public init(exportedAt: Date, sessions: [NoiseSessionBackupDTO]) {
        self.exportedAt = exportedAt
        self.sessions = sessions
    }
}

public enum NoiseExportError: Error, LocalizedError {
    case invalidBackupFormat
    case noSessionsToExport

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid DecibelLab JSON backup.")
        case .noSessionsToExport:
            return L10n.tr("There are no saved sound sessions available to export.")
        }
    }
}

public enum NoiseReportPDFService {
    /// Always instantiate per call so zero mutable formatter state is shared across threads.
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    // MARK: - CSV Export (RFC-4180 + Formula Injection Protection)

    public static func makeCSVString(
        sessions: [NoiseSession],
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = makeISOFormatter()
        let sorted = sessions.sorted { $0.startedAt > $1.startedAt }

        let headers = [
            "ID",
            "Started At",
            "Title",
            "Location",
            "Preset",
            "Weighting",
            "Response",
            "Duration (s)",
            "Min (dB)",
            "Avg (dB)",
            "Max (dB)",
            "LAeq (dB)",
            "Calibration Offset (dB)",
            "Threshold (dB)",
            "Exceedances",
            "NIOSH Dose (%)",
            "OSHA Dose (%)",
            "Demo",
            "Notes"
        ]

        var rows: [String] = [headers.joined(separator: ",")]
        rows.reserveCapacity(sorted.count + 1)

        for session in sorted {
            let fields: [(value: String, isText: Bool)] = [
                (session.id.uuidString, false),
                (formatter.string(from: session.startedAt), false),
                (session.title, true),
                (session.locationLabel, true),
                (session.preset.localizedTitle(locale: locale), true),
                (session.weighting.shortUnit, false),
                (session.responseSpeed.shortTitle(locale: locale), true),
                (String(format: "%.1f", session.durationSeconds), false),
                (String(format: "%.1f", session.minDB), false),
                (String(format: "%.1f", session.avgDB), false),
                (String(format: "%.1f", session.maxDB), false),
                (String(format: "%.1f", session.laeqDB), false),
                (String(format: "%.1f", session.calibrationOffsetDB), false),
                (String(format: "%.1f", session.thresholdDB), false),
                ("\(session.exceedanceCount)", false),
                (String(format: "%.2f", session.nioshDosePercent), false),
                (String(format: "%.2f", session.oshaDosePercent), false),
                (session.isDemo ? "true" : "false", false),
                (session.notes, true)
            ]

            let row = fields
                .map { csvEscape($0.value, guardFormula: $0.isText) }
                .joined(separator: ",")
            rows.append(row)
        }

        return rows.joined(separator: "\n")
    }

    public static func writeCSVFile(
        sessions: [NoiseSession],
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        guard !sessions.isEmpty else {
            throw NoiseExportError.noSessionsToExport
        }
        let csv = makeCSVString(sessions: sessions, locale: locale)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DecibelLab-Sessions-\(fileDateStamp()).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Lossless JSON Backup & Deduplicated Restore

    public static func makeJSONData(sessions: [NoiseSession]) throws -> Data {
        let sorted = sessions.sorted { $0.startedAt > $1.startedAt }
        let dtos = sorted.map(NoiseSessionBackupDTO.init(from:))
        let archive = DecibelLabBackupArchive(sessions: dtos)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func writeJSONFile(sessions: [NoiseSession]) throws -> URL {
        let data = try makeJSONData(sessions: sessions)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DecibelLab-Backup-\(fileDateStamp()).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedNoiseBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let archive: DecibelLabBackupArchive
        if let decodedArchive = try? decoder.decode(DecibelLabBackupArchive.self, from: data) {
            archive = decodedArchive
        } else if let bareSessions = try? decoder.decode([NoiseSessionBackupDTO].self, from: data) {
            archive = DecibelLabBackupArchive(sessions: bareSessions)
        } else {
            throw NoiseExportError.invalidBackupFormat
        }

        var seenSessionIDs = Set<UUID>()
        var cleanSessions: [NoiseSessionBackupDTO] = []
        cleanSessions.reserveCapacity(archive.sessions.count)

        for raw in archive.sessions {
            guard seenSessionIDs.insert(raw.id).inserted else { continue }
            guard raw.avgDB.isFinite, raw.maxDB.isFinite, raw.minDB.isFinite, raw.durationSeconds >= 0 else {
                continue
            }

            let preset = AcousticEnvironmentPreset(rawValue: raw.presetRaw) ?? .custom
            let weighting = FrequencyWeighting(rawValue: raw.weightingRaw) ?? .aWeighted
            let speed = MeterResponseSpeed(rawValue: raw.responseSpeedRaw) ?? .fast
            let cleanTitle = NoiseSession.sanitizeTitle(raw.title, fallbackPreset: preset)

            var seenSampleIDs = Set<UUID>()
            var cleanSamples: [NoiseSamplePointBackupDTO] = []
            for sample in raw.samples {
                guard seenSampleIDs.insert(sample.id).inserted else { continue }
                guard sample.decibelValue.isFinite, sample.elapsedSeconds >= 0 else { continue }
                let sampleWeighting = FrequencyWeighting(rawValue: sample.weightingRaw) ?? weighting
                cleanSamples.append(
                    NoiseSamplePointBackupDTO(
                        id: sample.id,
                        sessionID: raw.id,
                        timestamp: sample.timestamp,
                        elapsedSeconds: sample.elapsedSeconds,
                        decibelValue: sample.decibelValue,
                        peakDecibelValue: max(sample.decibelValue, sample.peakDecibelValue),
                        weightingRaw: sampleWeighting.rawValue,
                        isExceedance: sample.isExceedance
                    )
                )
            }

            cleanSessions.append(
                NoiseSessionBackupDTO(
                    id: raw.id,
                    title: cleanTitle,
                    locationLabel: raw.locationLabel.trimmingCharacters(in: .whitespacesAndNewlines),
                    presetRaw: preset.rawValue,
                    weightingRaw: weighting.rawValue,
                    responseSpeedRaw: speed.rawValue,
                    startedAt: raw.startedAt,
                    endedAt: raw.endedAt >= raw.startedAt ? raw.endedAt : raw.startedAt,
                    durationSeconds: raw.durationSeconds,
                    minDB: raw.minDB,
                    avgDB: raw.avgDB,
                    maxDB: raw.maxDB,
                    laeqDB: raw.laeqDB > 0 ? raw.laeqDB : raw.avgDB,
                    calibrationOffsetDB: min(AppConstants.maxCalibrationOffsetDB, max(AppConstants.minCalibrationOffsetDB, raw.calibrationOffsetDB)),
                    thresholdDB: min(AppConstants.maxMonitorThresholdDB, max(AppConstants.minMonitorThresholdDB, raw.thresholdDB)),
                    exceedanceCount: max(0, raw.exceedanceCount),
                    nioshDosePercent: max(0, raw.nioshDosePercent),
                    oshaDosePercent: max(0, raw.oshaDosePercent),
                    isDemo: raw.isDemo,
                    notes: raw.notes.trimmingCharacters(in: .whitespacesAndNewlines),
                    samples: cleanSamples
                )
            )
        }

        return DecodedNoiseBackup(exportedAt: archive.exportedAt, sessions: cleanSessions)
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedNoiseBackup,
        into context: ModelContext
    ) -> (sessionsInserted: Int, samplesInserted: Int) {
        let existingSessions = (try? context.fetch(FetchDescriptor<NoiseSession>())) ?? []
        let existingSessionIDs = Set(existingSessions.map(\.id))

        var insertedSessions = 0
        var insertedSamples = 0

        for dto in backup.sessions where !existingSessionIDs.contains(dto.id) {
            let preset = AcousticEnvironmentPreset(rawValue: dto.presetRaw) ?? .custom
            let weighting = FrequencyWeighting(rawValue: dto.weightingRaw) ?? .aWeighted
            let speed = MeterResponseSpeed(rawValue: dto.responseSpeedRaw) ?? .fast

            let session = NoiseSession(
                id: dto.id,
                title: dto.title,
                locationLabel: dto.locationLabel,
                preset: preset,
                weighting: weighting,
                responseSpeed: speed,
                startedAt: dto.startedAt,
                endedAt: dto.endedAt,
                durationSeconds: dto.durationSeconds,
                minDB: dto.minDB,
                avgDB: dto.avgDB,
                maxDB: dto.maxDB,
                laeqDB: dto.laeqDB,
                calibrationOffsetDB: dto.calibrationOffsetDB,
                thresholdDB: dto.thresholdDB,
                exceedanceCount: dto.exceedanceCount,
                nioshDosePercent: dto.nioshDosePercent,
                oshaDosePercent: dto.oshaDosePercent,
                isDemo: dto.isDemo,
                notes: dto.notes
            )

            context.insert(session)
            var restoredPoints: [NoiseSamplePoint] = []
            restoredPoints.reserveCapacity(dto.samples.count)
            for sampleDTO in dto.samples {
                let pointWeighting = FrequencyWeighting(rawValue: sampleDTO.weightingRaw) ?? weighting
                let point = NoiseSamplePoint(
                    id: sampleDTO.id,
                    sessionID: session.id,
                    timestamp: sampleDTO.timestamp,
                    elapsedSeconds: sampleDTO.elapsedSeconds,
                    decibelValue: sampleDTO.decibelValue,
                    peakDecibelValue: sampleDTO.peakDecibelValue,
                    weighting: pointWeighting,
                    isExceedance: sampleDTO.isExceedance,
                    session: session
                )
                restoredPoints.append(point)
                context.insert(point)
                insertedSamples += 1
            }
            session.samplePoints = restoredPoints
            insertedSessions += 1
        }

        try? context.save()
        return (insertedSessions, insertedSamples)
    }

    // MARK: - Multi-Page PDF Noise Evidence Report

    public static func makeEvidencePDFData(
        session: NoiseSession,
        locale: Locale = L10n.activeLocale
    ) -> Data {
        #if canImport(UIKit)
        let samples = session.sortedSamplePoints
        let generatedText = formatDateTime(Date(), locale: locale)
        let sessionDateText = formatDateTime(session.startedAt, locale: locale)

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let footerTopY = pageRect.height - 48
        let maxContentY = footerTopY - 12

        let brandNavy = UIColor(red: 13 / 255, green: 34 / 255, blue: 61 / 255, alpha: 1)
        let brandCyan = UIColor(red: 2 / 255, green: 132 / 255, blue: 199 / 255, alpha: 1)
        let softCyan = UIColor(red: 240 / 255, green: 249 / 255, blue: 255 / 255, alpha: 1)
        let slatePrimary = UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1)
        let slateSecondary = UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1)
        let slateTertiary = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let borderGray = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
        let warningBg = UIColor(red: 254 / 255, green: 249 / 255, blue: 195 / 255, alpha: 1)
        let warningBorder = UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 0.45)

        let leftStyle = NSMutableParagraphStyle()
        leftStyle.alignment = .left
        leftStyle.lineBreakMode = .byTruncatingTail

        let leftWrapStyle = NSMutableParagraphStyle()
        leftWrapStyle.alignment = .left
        leftWrapStyle.lineBreakMode = .byWordWrapping

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        rightStyle.lineBreakMode = .byTruncatingTail

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: AppConstants.appName,
            kCGPDFContextTitle as String: L10n.tr("DecibelLab Noise Evidence Report", locale: locale)
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

        return renderer.pdfData { context in
            var pageNumber = 0
            var cursorY: CGFloat = margin

            func drawFooter(on cgContext: CGContext) {
                cgContext.saveGState()
                cgContext.setStrokeColor(borderGray.cgColor)
                cgContext.setLineWidth(0.75)
                cgContext.move(to: CGPoint(x: margin, y: footerTopY))
                cgContext.addLine(to: CGPoint(x: margin + contentWidth, y: footerTopY))
                cgContext.strokePath()
                cgContext.restoreGState()

                let notice = L10n.tr(
                    "Generated on-device by DecibelLab · Indicative log only; not a Type 1/2 SLM, NIOSH/OSHA, or medical device.",
                    locale: locale
                )
                let noticeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.0, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                notice.draw(in: CGRect(x: margin, y: footerTopY + 9, width: contentWidth - 84, height: 14), withAttributes: noticeAttrs)

                let pageLabel = L10n.tr("Page %lld", locale: locale, arguments: [pageNumber])
                let pageAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                pageLabel.draw(in: CGRect(x: margin + contentWidth - 84, y: footerTopY + 9, width: 84, height: 14), withAttributes: pageAttrs)
            }

            func beginPage(isContinuation: Bool) {
                if pageNumber > 0 {
                    drawFooter(on: context.cgContext)
                }
                context.beginPage()
                pageNumber += 1

                if isContinuation {
                    let barRect = CGRect(x: margin, y: margin, width: contentWidth, height: 28)
                    let path = UIBezierPath(roundedRect: barRect, cornerRadius: 8)
                    brandNavy.setFill()
                    path.fill()

                    let titleAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 10.2, weight: .bold),
                        .foregroundColor: UIColor.white,
                        .paragraphStyle: leftStyle
                    ]
                    "\(AppConstants.appName) · \(session.title)".draw(
                        in: CGRect(x: margin + 12, y: margin + 7, width: contentWidth - 140, height: 15),
                        withAttributes: titleAttrs
                    )

                    let dateAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 9.0, weight: .medium),
                        .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                        .paragraphStyle: rightStyle
                    ]
                    generatedText.draw(
                        in: CGRect(x: margin + contentWidth - 128, y: margin + 8, width: 116, height: 14),
                        withAttributes: dateAttrs
                    )
                    cursorY = barRect.maxY + 14
                } else {
                    cursorY = margin
                }
            }

            func ensureSpace(_ heightNeeded: CGFloat, onPageBreak: (() -> Void)? = nil) {
                if cursorY + heightNeeded > maxContentY {
                    beginPage(isContinuation: true)
                    onPageBreak?()
                }
            }

            func drawKPICard(
                rect: CGRect,
                title: String,
                value: String,
                subtitle: String,
                fillColor: UIColor = cardSurface,
                valueColor: UIColor = slatePrimary
            ) {
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 10)
                fillColor.setFill()
                path.fill()
                borderGray.setStroke()
                path.lineWidth = 0.8
                path.stroke()

                let titleAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                title.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 9, width: rect.width - 20, height: 12), withAttributes: titleAttrs)

                let valueAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 15.5, weight: .bold),
                    .foregroundColor: valueColor,
                    .paragraphStyle: leftStyle
                ]
                value.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 24, width: rect.width - 20, height: 21), withAttributes: valueAttrs)

                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.2, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                subtitle.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 47, width: rect.width - 20, height: 13), withAttributes: subAttrs)
            }

            beginPage(isContinuation: false)

            // 1. Header Banner
            let headerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 86)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 12)
            brandNavy.setFill()
            headerPath.fill()

            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 20, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: leftStyle
            ]
            AppConstants.appName.draw(in: CGRect(x: margin + 16, y: cursorY + 12, width: 250, height: 25), withAttributes: brandAttrs)

            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Noise Evidence Report", locale: locale).draw(
                in: CGRect(x: margin + 16, y: cursorY + 39, width: 280, height: 16),
                withAttributes: subtitleAttrs
            )

            let locPart = session.locationLabel.isEmpty ? session.preset.localizedTitle(locale: locale) : session.locationLabel
            let sessionLine = "\(session.title) · \(locPart)"
            let sessionLineAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: leftStyle
            ]
            sessionLine.draw(in: CGRect(x: margin + 16, y: cursorY + 58, width: 320, height: 14), withAttributes: sessionLineAttrs)

            let metaAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.2, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: rightStyle
            ]
            L10n.tr("Recorded %@", locale: locale, arguments: [sessionDateText]).draw(
                in: CGRect(x: margin + contentWidth - 210, y: cursorY + 16, width: 194, height: 15),
                withAttributes: metaAttrs
            )
            L10n.tr("Generated %@", locale: locale, arguments: [generatedText]).draw(
                in: CGRect(x: margin + contentWidth - 210, y: cursorY + 36, width: 194, height: 15),
                withAttributes: metaAttrs
            )

            cursorY = headerRect.maxY + 14

            // 2. KPI Summary Cards
            let cardGap: CGFloat = 10
            let kpiWidth = (contentWidth - cardGap * 3) / 4
            let kpiHeight: CGFloat = 68
            let zoneColor = uiColor(for: session.exposureZone)

            drawKPICard(
                rect: CGRect(x: margin, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: "LAeq",
                value: String(format: "%.1f %@", session.laeqDB, session.weighting.shortUnit),
                subtitle: session.exposureZone.localizedTitle(locale: locale),
                fillColor: softCyan,
                valueColor: zoneColor
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap), y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Peak Max", locale: locale),
                value: String(format: "%.1f %@", session.maxDB, session.weighting.shortUnit),
                subtitle: L10n.tr("%lld exceedances", locale: locale, arguments: [session.exceedanceCount])
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap) * 2, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Average / Min", locale: locale),
                value: String(format: "%.1f / %.1f", session.avgDB, session.minDB),
                subtitle: L10n.tr("Threshold %.0f dB", locale: locale, arguments: [session.thresholdDB])
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap) * 3, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Duration", locale: locale),
                value: session.formattedDuration,
                subtitle: "\(session.responseSpeed.shortTitle(locale: locale)) · \(String(format: "%+.1f dB", session.calibrationOffsetDB))"
            )

            cursorY += kpiHeight + 14

            // 3. Dose & Metadata Strip
            let metaBoxRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 34)
            let metaBoxPath = UIBezierPath(roundedRect: metaBoxRect, cornerRadius: 8)
            cardSurface.setFill()
            metaBoxPath.fill()
            borderGray.setStroke()
            metaBoxPath.lineWidth = 0.7
            metaBoxPath.stroke()

            let doseSummary = String(
                format: "%@: NIOSH %.1f%% · OSHA %.1f%% · %@: %+.1f dB",
                L10n.tr("Exposure Dose", locale: locale),
                session.nioshDosePercent,
                session.oshaDosePercent,
                L10n.tr("Mic Calibration", locale: locale),
                session.calibrationOffsetDB
            )
            let doseAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 9.2, weight: .semibold),
                .foregroundColor: slateSecondary,
                .paragraphStyle: leftStyle
            ]
            doseSummary.draw(in: CGRect(x: margin + 12, y: cursorY + 10, width: contentWidth - 24, height: 15), withAttributes: doseAttrs)

            cursorY = metaBoxRect.maxY + 16

            // 4. SPL Timeline Chart
            let chartTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .bold),
                .foregroundColor: slatePrimary,
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Sound Pressure Timeline", locale: locale).draw(
                in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 16),
                withAttributes: chartTitleAttrs
            )
            cursorY += 20

            let chartRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 146)
            drawTimelineChart(
                in: context.cgContext,
                rect: chartRect,
                samples: samples,
                thresholdDB: session.thresholdDB,
                lineColor: brandCyan,
                borderGray: borderGray,
                labelColor: slateTertiary
            )
            cursorY = chartRect.maxY + 18

            // 5. Paginated Sample Table
            let columns: [(title: String, width: CGFloat, alignRight: Bool)] = [
                (L10n.tr("Elapsed", locale: locale), 82, false),
                (L10n.tr("Timestamp", locale: locale), 156, false),
                (L10n.tr("Level", locale: locale), 88, true),
                (L10n.tr("Peak", locale: locale), 88, true),
                (L10n.tr("Zone / Status", locale: locale), contentWidth - 414, false)
            ]

            func drawTableHeader() {
                let headerH: CGFloat = 24
                let rect = CGRect(x: margin, y: cursorY, width: contentWidth, height: headerH)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
                softCyan.setFill()
                path.fill()

                var x = margin + 6
                for (index, col) in columns.enumerated() {
                    let padRight: CGFloat = (index == columns.count - 1) ? 10 : 6
                    let cellW = max(20, col.width - padRight)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                        .foregroundColor: brandNavy,
                        .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                    ]
                    col.title.draw(in: CGRect(x: x, y: cursorY + 6, width: cellW, height: 13), withAttributes: attrs)
                    x += col.width
                }
                cursorY += headerH + 2
            }

            ensureSpace(64)
            L10n.tr("Measurement Log", locale: locale).draw(
                in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 16),
                withAttributes: chartTitleAttrs
            )
            cursorY += 20
            drawTableHeader()

            if samples.isEmpty {
                let emptyAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9.5, weight: .regular),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("Summary session stored without per-second sample points.", locale: locale).draw(
                    in: CGRect(x: margin + 6, y: cursorY + 6, width: contentWidth - 12, height: 15),
                    withAttributes: emptyAttrs
                )
                cursorY += 26
            } else {
                let displaySamples = samples.prefix(180)
                for (index, sample) in displaySamples.enumerated() {
                    let rowH: CGFloat = 22
                    ensureSpace(rowH) {
                        drawTableHeader()
                    }
                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }

                    let elapsedStr = String(format: "%.0fs", sample.elapsedSeconds)
                    let timeStr = formatTimeOnly(sample.timestamp, locale: locale)
                    let levelStr = String(format: "%.1f %@", sample.decibelValue, sample.weighting.shortUnit)
                    let peakStr = String(format: "%.1f %@", sample.peakDecibelValue, sample.weighting.shortUnit)
                    let statusStr = sample.isExceedance
                        ? L10n.tr("Exceedance · %@", locale: locale, arguments: [sample.exposureZone.localizedTitle(locale: locale)])
                        : sample.exposureZone.localizedTitle(locale: locale)

                    let rowValues = [elapsedStr, timeStr, levelStr, peakStr, statusStr]
                    var x = margin + 6
                    for (colIndex, col) in columns.enumerated() {
                        let padRight: CGFloat = (colIndex == columns.count - 1) ? 10 : 6
                        let cellW = max(20, col.width - padRight)
                        let isAlert = colIndex == 4 && sample.isExceedance
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: (colIndex == 2 || colIndex == 3)
                                ? UIFont.monospacedDigitSystemFont(ofSize: 8.8, weight: .semibold)
                                : UIFont.systemFont(ofSize: 8.6, weight: isAlert ? .bold : .regular),
                            .foregroundColor: isAlert ? UIColor.systemRed : slateSecondary,
                            .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                        ]
                        rowValues[colIndex].draw(in: CGRect(x: x, y: cursorY + 5, width: cellW, height: 13), withAttributes: attrs)
                        x += col.width
                    }

                    let cg = context.cgContext
                    cg.saveGState()
                    cg.setStrokeColor(borderGray.cgColor)
                    cg.setLineWidth(0.5)
                    cg.move(to: CGPoint(x: margin, y: rowRect.maxY))
                    cg.addLine(to: CGPoint(x: margin + contentWidth, y: rowRect.maxY))
                    cg.strokePath()
                    cg.restoreGState()

                    cursorY += rowH
                }
            }

            // 6. Notes & Acoustic Accuracy Disclaimer
            if !session.notes.isEmpty {
                cursorY += 12
                ensureSpace(44)
                let noteAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.8, weight: .regular),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftWrapStyle
                ]
                "\(L10n.tr("Notes", locale: locale)): \(session.notes)".draw(
                    in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 34),
                    withAttributes: noteAttrs
                )
                cursorY += 36
            }

            cursorY += 14
            ensureSpace(68)
            let disclaimerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 60)
            let disclaimerPath = UIBezierPath(roundedRect: disclaimerRect, cornerRadius: 8)
            warningBg.setFill()
            disclaimerPath.fill()
            warningBorder.setStroke()
            disclaimerPath.lineWidth = 0.8
            disclaimerPath.stroke()

            let dTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                .foregroundColor: slatePrimary,
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Acoustic Calibration Notice", locale: locale).draw(
                in: CGRect(x: disclaimerRect.minX + 10, y: disclaimerRect.minY + 7, width: contentWidth - 20, height: 12),
                withAttributes: dTitleAttrs
            )

            let dBodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8.0, weight: .regular),
                .foregroundColor: slateSecondary,
                .paragraphStyle: leftWrapStyle
            ]
            L10n.tr(
                "DecibelLab computes indicative sound levels using built-in iOS MEMS microphone hardware and Accelerate vDSP filters. Readings are for personal and informational reference only — not a certified Type 1 or Type 2 sound level meter, official NIOSH/OSHA occupational safety compliance instrument, or medical hearing device.",
                locale: locale
            ).draw(
                in: CGRect(x: disclaimerRect.minX + 10, y: disclaimerRect.minY + 21, width: contentWidth - 20, height: 36),
                withAttributes: dBodyAttrs
            )

            drawFooter(on: context.cgContext)
        }
        #else
        return Data()
        #endif
    }

    public static func writeEvidencePDFFile(
        session: NoiseSession,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let data = makeEvidencePDFData(session: session, locale: locale)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DecibelLab-Evidence-\(fileDateStamp()).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func makeSummaryPDFData(
        sessions: [NoiseSession],
        rangeTitle: String,
        locale: Locale = L10n.activeLocale
    ) -> Data {
        #if canImport(UIKit)
        let sorted = sessions.sorted { $0.startedAt > $1.startedAt }
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let footerTopY = pageRect.height - 48
        let maxContentY = footerTopY - 12

        let brandNavy = UIColor(red: 13 / 255, green: 34 / 255, blue: 61 / 255, alpha: 1)
        let softCyan = UIColor(red: 240 / 255, green: 249 / 255, blue: 255 / 255, alpha: 1)
        let slatePrimary = UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1)
        let slateSecondary = UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1)
        let borderGray = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)

        let leftStyle = NSMutableParagraphStyle()
        leftStyle.alignment = .left
        leftStyle.lineBreakMode = .byTruncatingTail

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        rightStyle.lineBreakMode = .byTruncatingTail

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: AppConstants.appName,
            kCGPDFContextTitle as String: L10n.tr("DecibelLab Sessions Summary", locale: locale)
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        return renderer.pdfData { context in
            context.beginPage()
            var cursorY = margin

            let headerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 74)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 12)
            brandNavy.setFill()
            headerPath.fill()

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 19, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: leftStyle
            ]
            "\(AppConstants.appName) · \(L10n.tr("Noise Sessions Summary", locale: locale))".draw(
                in: CGRect(x: margin + 16, y: cursorY + 14, width: contentWidth - 32, height: 24),
                withAttributes: titleAttrs
            )

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                .paragraphStyle: leftStyle
            ]
            "\(rangeTitle) · \(L10n.tr("%lld sessions", locale: locale, arguments: [sorted.count]))".draw(
                in: CGRect(x: margin + 16, y: cursorY + 42, width: contentWidth - 32, height: 15),
                withAttributes: subAttrs
            )
            cursorY = headerRect.maxY + 16

            let columns: [(title: String, width: CGFloat, alignRight: Bool)] = [
                (L10n.tr("Date", locale: locale), 118, false),
                (L10n.tr("Session", locale: locale), 178, false),
                ("LAeq", 66, true),
                (L10n.tr("Peak", locale: locale), 66, true),
                (L10n.tr("Duration", locale: locale), contentWidth - 428, true)
            ]

            func drawHeader() {
                let rect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 24)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
                softCyan.setFill()
                path.fill()
                var x = margin + 6
                for col in columns {
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                        .foregroundColor: brandNavy,
                        .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                    ]
                    col.title.draw(in: CGRect(x: x, y: cursorY + 6, width: max(20, col.width - 8), height: 13), withAttributes: attrs)
                    x += col.width
                }
                cursorY += 26
            }

            drawHeader()

            for (index, item) in sorted.enumerated() {
                if cursorY + 24 > maxContentY {
                    context.beginPage()
                    cursorY = margin
                    drawHeader()
                }
                let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 24)
                if index % 2 == 1 {
                    cardSurface.setFill()
                    UIRectFill(rowRect)
                }
                let vals = [
                    formatDateTime(item.startedAt, locale: locale),
                    item.title,
                    String(format: "%.1f %@", item.laeqDB, item.weighting.shortUnit),
                    String(format: "%.1f", item.maxDB),
                    item.formattedDuration
                ]
                var x = margin + 6
                for (colIdx, col) in columns.enumerated() {
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: (colIdx == 2 || colIdx == 3)
                            ? UIFont.monospacedDigitSystemFont(ofSize: 8.8, weight: .semibold)
                            : UIFont.systemFont(ofSize: 8.8, weight: .regular),
                        .foregroundColor: colIdx == 1 ? slatePrimary : slateSecondary,
                        .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                    ]
                    vals[colIdx].draw(in: CGRect(x: x, y: cursorY + 5, width: max(20, col.width - 8), height: 14), withAttributes: attrs)
                    x += col.width
                }

                let cg = context.cgContext
                cg.saveGState()
                cg.setStrokeColor(borderGray.cgColor)
                cg.setLineWidth(0.5)
                cg.move(to: CGPoint(x: margin, y: rowRect.maxY))
                cg.addLine(to: CGPoint(x: margin + contentWidth, y: rowRect.maxY))
                cg.strokePath()
                cg.restoreGState()

                cursorY += 24
            }
        }
        #else
        return Data()
        #endif
    }

    public static func writeSummaryPDFFile(
        sessions: [NoiseSession],
        rangeTitle: String,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        guard !sessions.isEmpty else {
            throw NoiseExportError.noSessionsToExport
        }
        let data = makeSummaryPDFData(sessions: sessions, rangeTitle: rangeTitle, locale: locale)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DecibelLab-Summary-\(fileDateStamp()).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Private Drawing & Escaping Helpers

    #if canImport(UIKit)
    private static func drawTimelineChart(
        in cgContext: CGContext,
        rect: CGRect,
        samples: [NoiseSamplePoint],
        thresholdDB: Double,
        lineColor: UIColor,
        borderGray: UIColor,
        labelColor: UIColor
    ) {
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let bgPath = UIBezierPath(roundedRect: rect, cornerRadius: 10)
        cardSurface.setFill()
        bgPath.fill()
        borderGray.setStroke()
        bgPath.lineWidth = 0.8
        bgPath.stroke()

        let plotRect = rect.insetBy(dx: 34, dy: 16)
        let minDB: Double = 20.0
        let maxDB: Double = 120.0

        func yForDB(_ db: Double) -> CGFloat {
            let clamped = min(maxDB, max(minDB, db))
            let ratio = (clamped - minDB) / (maxDB - minDB)
            return plotRect.maxY - CGFloat(ratio) * plotRect.height
        }

        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 7.5, weight: .medium),
            .foregroundColor: labelColor
        ]

        // Horizontal reference lines (30, 50, 70, 90, 110 dB)
        for level in [30.0, 50.0, 70.0, 90.0, 110.0] {
            let y = yForDB(level)
            cgContext.saveGState()
            cgContext.setStrokeColor(borderGray.cgColor)
            cgContext.setLineWidth(0.6)
            cgContext.move(to: CGPoint(x: plotRect.minX, y: y))
            cgContext.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            cgContext.strokePath()
            cgContext.restoreGState()

            String(format: "%.0f", level).draw(
                in: CGRect(x: rect.minX + 6, y: y - 5, width: 24, height: 11),
                withAttributes: labelAttrs
            )
        }

        // Threshold dashed line
        let threshY = yForDB(thresholdDB)
        cgContext.saveGState()
        cgContext.setStrokeColor(UIColor.systemOrange.withAlphaComponent(0.85).cgColor)
        cgContext.setLineWidth(1.0)
        cgContext.setLineDash(phase: 0, lengths: [4, 3])
        cgContext.move(to: CGPoint(x: plotRect.minX, y: threshY))
        cgContext.addLine(to: CGPoint(x: plotRect.maxX, y: threshY))
        cgContext.strokePath()
        cgContext.restoreGState()

        guard !samples.isEmpty else { return }

        let count = samples.count
        let maxElapsed = max(1.0, samples.last?.elapsedSeconds ?? 1.0)
        let linePath = UIBezierPath()

        for (index, sample) in samples.enumerated() {
            let xFraction: CGFloat
            if count == 1 {
                xFraction = 0.5
            } else {
                xFraction = CGFloat(min(1.0, max(0.0, sample.elapsedSeconds / maxElapsed)))
            }
            let pt = CGPoint(
                x: plotRect.minX + xFraction * plotRect.width,
                y: yForDB(sample.decibelValue)
            )
            if index == 0 {
                linePath.move(to: pt)
            } else {
                linePath.addLine(to: pt)
            }
        }

        cgContext.saveGState()
        lineColor.setStroke()
        linePath.lineWidth = 1.6
        linePath.lineJoinStyle = .round
        linePath.stroke()
        cgContext.restoreGState()

        // Highlight exceedance dots
        for sample in samples where sample.isExceedance {
            let xFraction = count == 1 ? 0.5 : CGFloat(min(1.0, max(0.0, sample.elapsedSeconds / maxElapsed)))
            let pt = CGPoint(
                x: plotRect.minX + xFraction * plotRect.width,
                y: yForDB(sample.decibelValue)
            )
            let dot = UIBezierPath(ovalIn: CGRect(x: pt.x - 2.3, y: pt.y - 2.3, width: 4.6, height: 4.6))
            UIColor.systemRed.setFill()
            dot.fill()
        }
    }

    private static func uiColor(for zone: NoiseExposureZone) -> UIColor {
        switch zone {
        case .quiet: return UIColor(red: 16 / 255, green: 185 / 255, blue: 129 / 255, alpha: 1)
        case .moderate: return UIColor(red: 2 / 255, green: 132 / 255, blue: 199 / 255, alpha: 1)
        case .loud: return UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1)
        case .hazardous: return UIColor(red: 234 / 255, green: 88 / 255, blue: 12 / 255, alpha: 1)
        case .extreme: return UIColor(red: 220 / 255, green: 38 / 255, blue: 38 / 255, alpha: 1)
        }
    }
    #endif

    private static func csvEscape(_ raw: String, guardFormula: Bool) -> String {
        var value = raw
        if guardFormula {
            let dangerousPrefixes: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
            let rawStartsDangerous = value.first.map { dangerousPrefixes.contains($0) } ?? false
            let trimmedStartsDangerous = value.trimmingCharacters(in: .whitespaces).first.map { dangerousPrefixes.contains($0) } ?? false
            if rawStartsDangerous || trimmedStartsDangerous {
                value = "'" + value
            }
        }
        let doubled = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(doubled)\""
    }

    private static func formatDateTime(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private static func formatTimeOnly(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter.string(from: Date())
    }
}
