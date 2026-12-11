import Foundation
#if canImport(UIKit)
import UIKit
#endif

public struct BPProfileBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let relationshipLabel: String
    public let avatarSymbol: String
    public let accentColorHex: String
    public let targetSystolic: Int
    public let targetDiastolic: Int
    public let isPrimary: Bool
    public let createdAt: Date
    public let updatedAt: Date

    public init(from profile: BPProfile) {
        self.id = profile.id
        self.name = profile.name
        self.relationshipLabel = profile.relationshipLabel
        self.avatarSymbol = profile.avatarSymbol
        self.accentColorHex = profile.accentColorHex
        self.targetSystolic = profile.targetSystolic
        self.targetDiastolic = profile.targetDiastolic
        self.isPrimary = profile.isPrimary
        self.createdAt = profile.createdAt
        self.updatedAt = profile.updatedAt
    }

    public init(
        id: UUID,
        name: String,
        relationshipLabel: String,
        avatarSymbol: String,
        accentColorHex: String,
        targetSystolic: Int,
        targetDiastolic: Int,
        isPrimary: Bool,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.relationshipLabel = relationshipLabel
        self.avatarSymbol = avatarSymbol
        self.accentColorHex = accentColorHex
        self.targetSystolic = targetSystolic
        self.targetDiastolic = targetDiastolic
        self.isPrimary = isPrimary
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func toBPProfile() -> BPProfile {
        BPProfile(
            id: id,
            name: name,
            relationshipLabel: relationshipLabel,
            avatarSymbol: avatarSymbol,
            accentColorHex: accentColorHex,
            targetSystolic: targetSystolic,
            targetDiastolic: targetDiastolic,
            isPrimary: isPrimary,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

public struct BPReadingBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let profileID: UUID
    public let systolic: Int
    public let diastolic: Int
    public let pulse: Int?
    public let measuredAt: Date
    public let armRaw: String
    public let postureRaw: String
    public let tagsRaw: [String]
    public let medicationNote: String
    public let notes: String
    public let healthKitSampleID: String?
    public let createdAt: Date
    public let updatedAt: Date

    public init(from reading: BPReading) {
        self.id = reading.id
        self.profileID = reading.profileID
        self.systolic = reading.systolic
        self.diastolic = reading.diastolic
        self.pulse = reading.pulse
        self.measuredAt = reading.measuredAt
        self.armRaw = reading.armRaw
        self.postureRaw = reading.postureRaw
        self.tagsRaw = reading.tagsRaw
        self.medicationNote = reading.medicationNote
        self.notes = reading.notes
        self.healthKitSampleID = reading.healthKitSampleID
        self.createdAt = reading.createdAt
        self.updatedAt = reading.updatedAt
    }

    public init(
        id: UUID,
        profileID: UUID,
        systolic: Int,
        diastolic: Int,
        pulse: Int?,
        measuredAt: Date,
        armRaw: String,
        postureRaw: String,
        tagsRaw: [String],
        medicationNote: String,
        notes: String,
        healthKitSampleID: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.profileID = profileID
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulse = pulse
        self.measuredAt = measuredAt
        self.armRaw = armRaw
        self.postureRaw = postureRaw
        self.tagsRaw = tagsRaw
        self.medicationNote = medicationNote
        self.notes = notes
        self.healthKitSampleID = healthKitSampleID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func toBPReading() -> BPReading {
        BPReading(
            id: id,
            profileID: profileID,
            systolic: systolic,
            diastolic: diastolic,
            pulse: pulse,
            measuredAt: measuredAt,
            arm: MeasurementArm(rawValue: armRaw) ?? .left,
            posture: MeasurementPosture(rawValue: postureRaw) ?? .seated,
            tags: tagsRaw.compactMap(ReadingTag.init(rawValue:)),
            medicationNote: medicationNote,
            notes: notes,
            healthKitSampleID: healthKitSampleID,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

public struct PulseLogBackupEnvelope: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let profileCount: Int
    public let readingCount: Int
    public let profiles: [BPProfileBackupDTO]
    public let readings: [BPReadingBackupDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        profiles: [BPProfileBackupDTO],
        readings: [BPReadingBackupDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.profileCount = profiles.count
        self.readingCount = readings.count
        self.profiles = profiles
        self.readings = readings
    }
}

public struct DecodedBPBackup: Hashable, Sendable {
    public let profiles: [BPProfileBackupDTO]
    public let readings: [BPReadingBackupDTO]

    public init(profiles: [BPProfileBackupDTO], readings: [BPReadingBackupDTO]) {
        self.profiles = profiles
        self.readings = readings
    }
}

public enum BPExportError: Error, LocalizedError {
    case invalidBackupFormat
    case noReadingsToExport

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid PulseLog JSON backup.")
        case .noReadingsToExport:
            return L10n.tr("There are no readings available to export.")
        }
    }
}

public enum BPExportService {
    /// Always instantiate per call so there is zero shared mutable formatter state across threads.
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    // MARK: - CSV Export (RFC-4180 + Spreadsheet Formula Injection Guard)

    public static func makeCSVString(
        readings: [BPReading],
        profiles: [BPProfile] = [],
        locale: Locale = L10n.activeLocale
    ) -> String {
        let isoFormatter = makeISOFormatter()
        let profileNamesByID = Dictionary(
            profiles.map { ($0.id, $0.displayTitle) },
            uniquingKeysWith: { first, _ in first }
        )
        let sorted = readings.sorted { $0.measuredAt > $1.measuredAt }

        let headers = [
            "ID",
            "DateTime",
            "Profile",
            "Systolic(mmHg)",
            "Diastolic(mmHg)",
            "Pulse(bpm)",
            "Category",
            "PulsePressure",
            "MAP",
            "Arm",
            "Posture",
            "Tags",
            "Medication",
            "Notes"
        ]

        var rows: [String] = [headers.joined(separator: ",")]
        rows.reserveCapacity(sorted.count + 1)

        for reading in sorted {
            let profileName = profileNamesByID[reading.profileID] ?? L10n.tr("Me", locale: locale)
            let pulseText = reading.pulse.map(String.init) ?? ""
            let mapText = String(format: "%.1f", reading.meanArterialPressure)
            let tagsText = reading.tags.map(\.rawValue).joined(separator: ";")

            let fields: [(value: String, isText: Bool)] = [
                (reading.id.uuidString, false),
                (isoFormatter.string(from: reading.measuredAt), false),
                (profileName, true),
                ("\(reading.systolic)", false),
                ("\(reading.diastolic)", false),
                (pulseText, false),
                (reading.category.rawValue, false),
                ("\(reading.pulsePressure)", false),
                (mapText, false),
                (reading.arm.rawValue, false),
                (reading.posture.rawValue, false),
                (tagsText, true),
                (reading.medicationNote, true),
                (reading.notes, true)
            ]

            let row = fields
                .map { escapeCSVField($0.value, guardFormula: $0.isText) }
                .joined(separator: ",")
            rows.append(row)
        }

        return rows.joined(separator: "\n")
    }

    public static func writeCSVFile(
        readings: [BPReading],
        profiles: [BPProfile] = [],
        filePrefix: String = "PulseLog-Readings",
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let csv = makeCSVString(readings: readings, profiles: profiles, locale: locale)
        let filename = "\(filePrefix)-\(fileDateStamp()).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Lossless JSON Backup & Deduplicated Restore

    public static func makeJSONData(
        profiles: [BPProfile],
        readings: [BPReading]
    ) throws -> Data {
        let profileDTOs = profiles.map(BPProfileBackupDTO.init(from:))
        let readingDTOs = readings
            .sorted { $0.measuredAt > $1.measuredAt }
            .map(BPReadingBackupDTO.init(from:))

        let envelope = PulseLogBackupEnvelope(
            schemaVersion: 1,
            exportedAt: Date(),
            profiles: profileDTOs,
            readings: readingDTOs
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    public static func writeJSONFile(
        profiles: [BPProfile],
        readings: [BPReading]
    ) throws -> URL {
        let data = try makeJSONData(profiles: profiles, readings: readings)
        let filename = "PulseLog-Backup-\(fileDateStamp()).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedBPBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let rawProfiles: [BPProfileBackupDTO]
        let rawReadings: [BPReadingBackupDTO]

        if let envelope = try? decoder.decode(PulseLogBackupEnvelope.self, from: data) {
            rawProfiles = envelope.profiles
            rawReadings = envelope.readings
        } else if let bareReadings = try? decoder.decode([BPReadingBackupDTO].self, from: data) {
            rawProfiles = []
            rawReadings = bareReadings
        } else {
            throw BPExportError.invalidBackupFormat
        }

        // Deduplicate profiles by ID and sanitize blank names.
        var seenProfileIDs = Set<UUID>()
        var sanitizedProfiles: [BPProfileBackupDTO] = []
        sanitizedProfiles.reserveCapacity(rawProfiles.count)
        for dto in rawProfiles {
            guard !seenProfileIDs.contains(dto.id) else { continue }
            seenProfileIDs.insert(dto.id)
            let cleaned = dto.toBPProfile()
            sanitizedProfiles.append(BPProfileBackupDTO(from: cleaned))
        }

        // Deduplicate readings by ID, reject impossible non-positive vitals, and clamp valid readings.
        var seenReadingIDs = Set<UUID>()
        var sanitizedReadings: [BPReadingBackupDTO] = []
        sanitizedReadings.reserveCapacity(rawReadings.count)
        for dto in rawReadings {
            guard !seenReadingIDs.contains(dto.id) else { continue }
            guard dto.systolic > 0, dto.diastolic > 0 else { continue }
            seenReadingIDs.insert(dto.id)
            let cleaned = dto.toBPReading()
            sanitizedReadings.append(BPReadingBackupDTO(from: cleaned))
        }

        return DecodedBPBackup(profiles: sanitizedProfiles, readings: sanitizedReadings)
    }

    // MARK: - Printable Multi-Page Doctor PDF Report

    public static func makeDoctorPDFData(
        readings: [BPReading],
        profileName: String,
        rangeTitle: String,
        targetSystolic: Int = 120,
        targetDiastolic: Int = 80,
        locale: Locale = L10n.activeLocale
    ) -> Data {
        #if canImport(UIKit)
        let sorted = readings.sorted { $0.measuredAt > $1.measuredAt }
        let overall = BPAnalytics.metrics(for: sorted)
        let split = BPAnalytics.morningEveningSplit(for: sorted)
        let breakdown = BPAnalytics.categoryBreakdown(for: sorted)
        let dailyPoints = BPAnalytics.dailyAverages(for: sorted)

        let generatedDateText = BPFormatting.formatShortDate(Date(), locale: locale)
        let safeProfileName = profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? L10n.tr("Me", locale: locale)
            : profileName
        let safeTargetSys = min(160, max(90, targetSystolic))
        let safeTargetDia = min(110, max(60, min(targetDiastolic, safeTargetSys - 10)))

        // US Letter (612 × 792 pt)
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let footerTopY = pageRect.height - 48
        let maxContentY = footerTopY - 12

        // Clinical Calm Palette
        let navy = UIColor(red: 23 / 255, green: 58 / 255, blue: 122 / 255, alpha: 1)
        let navySoft = UIColor(red: 239 / 255, green: 246 / 255, blue: 255 / 255, alpha: 1)
        let teal = UIColor(red: 15 / 255, green: 118 / 255, blue: 110 / 255, alpha: 1)
        let targetGreen = UIColor(red: 21 / 255, green: 128 / 255, blue: 61 / 255, alpha: 0.65)
        let slatePrimary = UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1)
        let slateSecondary = UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1)
        let slateTertiary = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let borderGray = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
        let warningBg = UIColor(red: 254 / 255, green: 249 / 255, blue: 195 / 255, alpha: 1)
        let warningBorder = UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 0.4)

        func color(for category: BPCategory) -> UIColor {
            switch category {
            case .normal: return UIColor(red: 21 / 255, green: 128 / 255, blue: 61 / 255, alpha: 1)
            case .elevated: return UIColor(red: 161 / 255, green: 98 / 255, blue: 7 / 255, alpha: 1)
            case .stage1: return UIColor(red: 194 / 255, green: 65 / 255, blue: 12 / 255, alpha: 1)
            case .stage2: return UIColor(red: 220 / 255, green: 38 / 255, blue: 38 / 255, alpha: 1)
            case .crisis: return UIColor(red: 153 / 255, green: 27 / 255, blue: 27 / 255, alpha: 1)
            }
        }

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
            kCGPDFContextCreator as String: AppConstants.appDisplayName,
            kCGPDFContextTitle as String: L10n.tr("PulseLog Blood Pressure Report", locale: locale)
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

                let footerNotice = L10n.tr(
                    "Generated on-device by PulseLog · Informational log only, not a medical diagnosis.",
                    locale: locale
                )
                let noticeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.2, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                footerNotice.draw(
                    in: CGRect(x: margin, y: footerTopY + 9, width: contentWidth - 84, height: 14),
                    withAttributes: noticeAttrs
                )

                let pageText = L10n.tr("Page %lld", locale: locale, arguments: [Int64(pageNumber)])
                let pageAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                pageText.draw(
                    in: CGRect(x: margin + contentWidth - 84, y: footerTopY + 9, width: 84, height: 14),
                    withAttributes: pageAttrs
                )
            }

            func beginNewPage(isContinuation: Bool) {
                if pageNumber > 0 {
                    drawFooter(on: context.cgContext)
                }
                context.beginPage()
                pageNumber += 1

                if isContinuation {
                    let barRect = CGRect(x: margin, y: margin, width: contentWidth, height: 28)
                    let path = UIBezierPath(roundedRect: barRect, cornerRadius: 8)
                    navy.setFill()
                    path.fill()

                    let titleAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 10.5, weight: .bold),
                        .foregroundColor: UIColor.white,
                        .paragraphStyle: leftStyle
                    ]
                    let contTitle = "\(AppConstants.appDisplayName) · \(safeProfileName) · \(rangeTitle)"
                    contTitle.draw(
                        in: CGRect(x: margin + 12, y: margin + 7, width: contentWidth - 130, height: 15),
                        withAttributes: titleAttrs
                    )

                    let dateAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 9, weight: .medium),
                        .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                        .paragraphStyle: rightStyle
                    ]
                    generatedDateText.draw(
                        in: CGRect(x: margin + contentWidth - 118, y: margin + 8, width: 106, height: 14),
                        withAttributes: dateAttrs
                    )
                    cursorY = barRect.maxY + 14
                } else {
                    cursorY = margin
                }
            }

            func ensureSpace(_ heightNeeded: CGFloat, onPageBreak: (() -> Void)? = nil) {
                if cursorY + heightNeeded > maxContentY {
                    beginNewPage(isContinuation: true)
                    onPageBreak?()
                }
            }

            func drawSectionHeading(_ text: String) {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 12.5, weight: .bold),
                    .foregroundColor: slatePrimary,
                    .paragraphStyle: leftStyle
                ]
                text.draw(in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 17), withAttributes: attrs)
                cursorY += 20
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
                title.draw(in: CGRect(x: rect.minX + 12, y: rect.minY + 9, width: rect.width - 24, height: 12), withAttributes: titleAttrs)

                let valueAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 16.5, weight: .bold),
                    .foregroundColor: valueColor,
                    .paragraphStyle: leftStyle
                ]
                value.draw(in: CGRect(x: rect.minX + 12, y: rect.minY + 24, width: rect.width - 24, height: 22), withAttributes: valueAttrs)

                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                subtitle.draw(in: CGRect(x: rect.minX + 12, y: rect.minY + 48, width: rect.width - 24, height: 13), withAttributes: subAttrs)
            }

            // Start Page 1
            beginNewPage(isContinuation: false)

            // 1. Clinical Header Banner
            let headerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 82)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 12)
            navy.setFill()
            headerPath.fill()

            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 21, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: leftStyle
            ]
            AppConstants.appDisplayName.draw(
                in: CGRect(x: margin + 18, y: cursorY + 13, width: 260, height: 26),
                withAttributes: brandAttrs
            )

            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Blood Pressure Clinical Summary", locale: locale).draw(
                in: CGRect(x: margin + 18, y: cursorY + 41, width: 280, height: 16),
                withAttributes: subtitleAttrs
            )

            let patientAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: leftStyle
            ]
            let patientLine = "\(L10n.tr("Profile", locale: locale)): \(safeProfileName) · \(rangeTitle)"
            patientLine.draw(
                in: CGRect(x: margin + 18, y: cursorY + 59, width: 320, height: 14),
                withAttributes: patientAttrs
            )

            let metaAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: rightStyle
            ]
            L10n.tr("Generated %@", locale: locale, arguments: [generatedDateText]).draw(
                in: CGRect(x: margin + contentWidth - 196, y: cursorY + 18, width: 178, height: 15),
                withAttributes: metaAttrs
            )

            let countLine = L10n.tr("%lld readings logged", locale: locale, arguments: [Int64(sorted.count)])
            countLine.draw(
                in: CGRect(x: margin + contentWidth - 196, y: cursorY + 38, width: 178, height: 15),
                withAttributes: metaAttrs
            )

            let targetLine = "\(L10n.tr("Target BP", locale: locale)): \(BPFormatting.formatReadingWithUnit(systolic: safeTargetSys, diastolic: safeTargetDia, locale: locale))"
            targetLine.draw(
                in: CGRect(x: margin + contentWidth - 216, y: cursorY + 58, width: 198, height: 14),
                withAttributes: metaAttrs
            )

            cursorY = headerRect.maxY + 16

            // 2. Top Clinical Summary KPIs
            let cardGap: CGFloat = 10
            let kpiWidth = (contentWidth - cardGap * 2) / 3
            let kpiHeight: CGFloat = 68

            if let overall {
                let catColor = color(for: overall.category)
                drawKPICard(
                    rect: CGRect(x: margin, y: cursorY, width: kpiWidth, height: kpiHeight),
                    title: L10n.tr("Overall Average", locale: locale),
                    value: BPFormatting.formatReadingWithUnit(
                        systolic: overall.roundedSystolic,
                        diastolic: overall.roundedDiastolic,
                        locale: locale
                    ),
                    subtitle: L10n.tr(overall.category.localizedTitleKey, locale: locale),
                    fillColor: navySoft,
                    valueColor: catColor
                )

                drawKPICard(
                    rect: CGRect(x: margin + kpiWidth + cardGap, y: cursorY, width: kpiWidth, height: kpiHeight),
                    title: L10n.tr("Systolic / Diastolic Range", locale: locale),
                    value: "\(overall.minSystolic)–\(overall.maxSystolic) / \(overall.minDiastolic)–\(overall.maxDiastolic)",
                    subtitle: L10n.tr("Min–Max (mmHg)", locale: locale)
                )

                let pulseValue = overall.roundedPulse.map { BPFormatting.formatPulse($0, locale: locale) } ?? "—"
                let hemoSubtitle = "\(L10n.tr("PP", locale: locale)) \(Int(overall.avgPulsePressure.rounded())) · \(L10n.tr("MAP", locale: locale)) \(Int(overall.avgMAP.rounded()))"
                drawKPICard(
                    rect: CGRect(x: margin + (kpiWidth + cardGap) * 2, y: cursorY, width: kpiWidth, height: kpiHeight),
                    title: L10n.tr("Average Pulse", locale: locale),
                    value: pulseValue,
                    subtitle: hemoSubtitle
                )
            } else {
                drawKPICard(
                    rect: CGRect(x: margin, y: cursorY, width: contentWidth, height: kpiHeight),
                    title: L10n.tr("Overall Average", locale: locale),
                    value: "—",
                    subtitle: L10n.tr("No readings in selected period.", locale: locale)
                )
            }

            cursorY += kpiHeight + 10

            // 3. Morning vs. Evening Split
            let splitWidth = (contentWidth - cardGap) / 2
            let splitHeight: CGFloat = 66

            let morningVal = split.morning.map {
                BPFormatting.formatReadingWithUnit(
                    systolic: $0.roundedSystolic,
                    diastolic: $0.roundedDiastolic,
                    locale: locale
                )
            } ?? "—"
            let morningSub = split.morning.map {
                L10n.tr("%lld readings · 04:00–11:59", locale: locale, arguments: [Int64($0.count)])
            } ?? L10n.tr("No morning readings", locale: locale)

            let eveningVal = split.evening.map {
                BPFormatting.formatReadingWithUnit(
                    systolic: $0.roundedSystolic,
                    diastolic: $0.roundedDiastolic,
                    locale: locale
                )
            } ?? "—"
            let eveningSub = split.evening.map {
                L10n.tr("%lld readings · 17:00–03:59", locale: locale, arguments: [Int64($0.count)])
            } ?? L10n.tr("No evening readings", locale: locale)

            drawKPICard(
                rect: CGRect(x: margin, y: cursorY, width: splitWidth, height: splitHeight),
                title: L10n.tr("Morning Average", locale: locale),
                value: morningVal,
                subtitle: morningSub,
                valueColor: split.morning.map { color(for: $0.category) } ?? slatePrimary
            )

            drawKPICard(
                rect: CGRect(x: margin + splitWidth + cardGap, y: cursorY, width: splitWidth, height: splitHeight),
                title: L10n.tr("Evening Average", locale: locale),
                value: eveningVal,
                subtitle: eveningSub,
                valueColor: split.evening.map { color(for: $0.category) } ?? slatePrimary
            )

            cursorY += splitHeight + 14

            // 3.5. Blood Pressure Trend Chart (when >= 2 days of readings exist)
            if dailyPoints.count >= 2 {
                let chartBoxHeight: CGFloat = 128
                ensureSpace(chartBoxHeight + 14)

                let chartCardRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: chartBoxHeight)
                let chartCardPath = UIBezierPath(roundedRect: chartCardRect, cornerRadius: 10)
                cardSurface.setFill()
                chartCardPath.fill()
                borderGray.setStroke()
                chartCardPath.lineWidth = 0.8
                chartCardPath.stroke()

                let chartTitleAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10.5, weight: .bold),
                    .foregroundColor: slatePrimary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("Trends", locale: locale).draw(
                    in: CGRect(x: chartCardRect.minX + 12, y: chartCardRect.minY + 8, width: 160, height: 14),
                    withAttributes: chartTitleAttrs
                )

                // Legend (SYS / DIA / Target)
                let legendAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8, weight: .semibold),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                let legendItems: [(UIColor, String)] = [
                    (navy, L10n.tr("SYS", locale: locale)),
                    (teal, L10n.tr("DIA", locale: locale)),
                    (targetGreen, "\(L10n.tr("Target BP", locale: locale)) (\(safeTargetSys)/\(safeTargetDia))")
                ]
                var legendX = chartCardRect.maxX - 224
                for (dotColor, labelText) in legendItems {
                    let dotRect = CGRect(x: legendX, y: chartCardRect.minY + 12, width: 6, height: 6)
                    dotColor.setFill()
                    UIBezierPath(ovalIn: dotRect).fill()
                    labelText.draw(
                        in: CGRect(x: legendX + 9, y: chartCardRect.minY + 9, width: 92, height: 12),
                        withAttributes: legendAttrs
                    )
                    legendX += labelText.count > 6 ? 105 : 44
                }

                let plotRect = CGRect(
                    x: chartCardRect.minX + 36,
                    y: chartCardRect.minY + 28,
                    width: chartCardRect.width - 50,
                    height: chartBoxHeight - 50
                )

                let minDiaVal = min(dailyPoints.map(\.avgDiastolic).min() ?? 60, Double(safeTargetDia))
                let maxSysVal = max(dailyPoints.map(\.avgSystolic).max() ?? 140, Double(safeTargetSys))
                let yMin = max(40.0, floor((minDiaVal - 10.0) / 10.0) * 10.0)
                let yMax = min(260.0, max(yMin + 40.0, ceil((maxSysVal + 12.0) / 10.0) * 10.0))

                func yPos(for value: Double) -> CGFloat {
                    let ratio = (value - yMin) / (yMax - yMin)
                    return plotRect.maxY - CGFloat(min(1.0, max(0.0, ratio))) * plotRect.height
                }

                func xPos(for index: Int) -> CGFloat {
                    guard dailyPoints.count > 1 else { return plotRect.midX }
                    let ratio = CGFloat(index) / CGFloat(dailyPoints.count - 1)
                    return plotRect.minX + ratio * plotRect.width
                }

                let cg = context.cgContext
                cg.saveGState()

                // Horizontal Y-axis gridlines (min, mid, max)
                let yTicks = [yMin, (yMin + yMax) / 2.0, yMax]
                let tickAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 7.5, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                for tick in yTicks {
                    let py = yPos(for: tick)
                    cg.setStrokeColor(borderGray.cgColor)
                    cg.setLineWidth(0.6)
                    cg.setLineDash(phase: 0, lengths: [])
                    cg.move(to: CGPoint(x: plotRect.minX, y: py))
                    cg.addLine(to: CGPoint(x: plotRect.maxX, y: py))
                    cg.strokePath()

                    "\(Int(tick.rounded()))".draw(
                        in: CGRect(x: chartCardRect.minX + 6, y: py - 5, width: 26, height: 10),
                        withAttributes: tickAttrs
                    )
                }

                // Target reference dashed lines
                for targetValue in [Double(safeTargetSys), Double(safeTargetDia)] {
                    let py = yPos(for: targetValue)
                    cg.setStrokeColor(targetGreen.cgColor)
                    cg.setLineWidth(0.8)
                    cg.setLineDash(phase: 0, lengths: [3, 3])
                    cg.move(to: CGPoint(x: plotRect.minX, y: py))
                    cg.addLine(to: CGPoint(x: plotRect.maxX, y: py))
                    cg.strokePath()
                }
                cg.setLineDash(phase: 0, lengths: [])

                // Systolic & Diastolic Lines
                func strokeSeries(color: UIColor, values: [Double]) {
                    guard values.count >= 2 else { return }
                    let linePath = UIBezierPath()
                    for (idx, val) in values.enumerated() {
                        let pt = CGPoint(x: xPos(for: idx), y: yPos(for: val))
                        if idx == 0 {
                            linePath.move(to: pt)
                        } else {
                            linePath.addLine(to: pt)
                        }
                    }
                    color.setStroke()
                    linePath.lineWidth = 1.8
                    linePath.lineJoinStyle = .round
                    linePath.lineCapStyle = .round
                    linePath.stroke()

                    color.setFill()
                    for (idx, val) in values.enumerated() {
                        let pt = CGPoint(x: xPos(for: idx), y: yPos(for: val))
                        let marker = UIBezierPath(ovalIn: CGRect(x: pt.x - 2.3, y: pt.y - 2.3, width: 4.6, height: 4.6))
                        marker.fill()
                    }
                }

                strokeSeries(color: navy, values: dailyPoints.map(\.avgSystolic))
                strokeSeries(color: teal, values: dailyPoints.map(\.avgDiastolic))
                cg.restoreGState()

                // X-axis first & last date labels
                let xLabelAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 7.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                let xLabelRightAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 7.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                if let firstDay = dailyPoints.first?.date {
                    BPFormatting.formatShortDate(firstDay, locale: locale).draw(
                        in: CGRect(x: plotRect.minX, y: plotRect.maxY + 5, width: 120, height: 11),
                        withAttributes: xLabelAttrs
                    )
                }
                if let lastDay = dailyPoints.last?.date {
                    BPFormatting.formatShortDate(lastDay, locale: locale).draw(
                        in: CGRect(x: plotRect.maxX - 120, y: plotRect.maxY + 5, width: 120, height: 11),
                        withAttributes: xLabelRightAttrs
                    )
                }

                cursorY += chartBoxHeight + 14
            } else {
                cursorY += 2
            }

            // 4. AHA / ACC Category Distribution
            ensureSpace(112)
            drawSectionHeading(L10n.tr("AHA / ACC Category Breakdown", locale: locale))

            let barMaxWidth: CGFloat = 210
            for entry in breakdown {
                let rowY = cursorY
                let catColor = color(for: entry.category)

                let dotRect = CGRect(x: margin + 2, y: rowY + 4, width: 8, height: 8)
                let dotPath = UIBezierPath(ovalIn: dotRect)
                catColor.setFill()
                dotPath.fill()

                let nameAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9.2, weight: .semibold),
                    .foregroundColor: slatePrimary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr(entry.category.localizedTitleKey, locale: locale).draw(
                    in: CGRect(x: margin + 16, y: rowY + 1, width: 148, height: 14),
                    withAttributes: nameAttrs
                )

                let rangeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                entry.category.thresholdRangeText.draw(
                    in: CGRect(x: margin + 168, y: rowY + 2, width: 78, height: 13),
                    withAttributes: rangeAttrs
                )

                let trackRect = CGRect(x: margin + 250, y: rowY + 4, width: barMaxWidth, height: 8)
                let trackPath = UIBezierPath(roundedRect: trackRect, cornerRadius: 4)
                borderGray.setFill()
                trackPath.fill()

                let fillW = barMaxWidth * CGFloat(min(100, max(0, entry.percentage)) / 100.0)
                if fillW > 0 {
                    let fillRect = CGRect(x: trackRect.minX, y: trackRect.minY, width: max(4, fillW), height: 8)
                    let fillPath = UIBezierPath(roundedRect: fillRect, cornerRadius: 4)
                    catColor.setFill()
                    fillPath.fill()
                }

                let statText = "\(entry.count) (\(Int(entry.percentage.rounded()))%)"
                let statAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: rightStyle
                ]
                statText.draw(
                    in: CGRect(x: margin + contentWidth - 74, y: rowY + 1, width: 74, height: 14),
                    withAttributes: statAttrs
                )

                cursorY += 17
            }

            cursorY += 14

            // 5. Readings Log Table (auto-paginating)
            let columns: [(title: String, width: CGFloat, alignRight: Bool)] = [
                (L10n.tr("Date & Time", locale: locale), 112, false),
                (L10n.tr("BP (mmHg)", locale: locale), 68, true),
                (L10n.tr("Pulse", locale: locale), 48, true),
                (L10n.tr("Category", locale: locale), 88, false),
                (L10n.tr("Arm / Posture", locale: locale), 94, false),
                (L10n.tr("Medication & Notes", locale: locale), 130, false)
            ]

            func drawTableHeader() {
                let headerH: CGFloat = 24
                let rect = CGRect(x: margin, y: cursorY, width: contentWidth, height: headerH)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
                navySoft.setFill()
                path.fill()

                var x = margin + 6
                for (index, col) in columns.enumerated() {
                    let padRight: CGFloat = (index == columns.count - 1) ? 10 : 6
                    let cellW = max(20, col.width - padRight)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                        .foregroundColor: navy,
                        .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                    ]
                    col.title.draw(
                        in: CGRect(x: x, y: cursorY + 6, width: cellW, height: 13),
                        withAttributes: attrs
                    )
                    x += col.width
                }
                cursorY += headerH + 2
            }

            ensureSpace(64)
            drawSectionHeading(L10n.tr("Readings Log", locale: locale))
            drawTableHeader()

            if sorted.isEmpty {
                let emptyAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10, weight: .regular),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("No readings recorded for this period.", locale: locale).draw(
                    in: CGRect(x: margin + 6, y: cursorY + 6, width: contentWidth - 12, height: 16),
                    withAttributes: emptyAttrs
                )
                cursorY += 28
            } else {
                for (index, reading) in sorted.enumerated() {
                    let rowH: CGFloat = 25
                    ensureSpace(rowH) {
                        drawTableHeader()
                    }

                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }

                    let dateStr = BPFormatting.formatDateTime(reading.measuredAt, locale: locale)
                    let bpStr = BPFormatting.formatReading(systolic: reading.systolic, diastolic: reading.diastolic)
                    let pulseStr = reading.pulse.map { "\($0)" } ?? "—"
                    let catStr = L10n.tr(reading.category.localizedShortTitleKey, locale: locale)
                    let armPostureStr = "\(L10n.tr(reading.arm.localizedTitleKey, locale: locale)) · \(L10n.tr(reading.posture.localizedTitleKey, locale: locale))"

                    var noteParts: [String] = []
                    if !reading.medicationNote.isEmpty {
                        noteParts.append(reading.medicationNote)
                    }
                    if !reading.notes.isEmpty {
                        noteParts.append(reading.notes)
                    }
                    let notesStr = noteParts.isEmpty ? "—" : noteParts.joined(separator: " · ")

                    let rowValues = [dateStr, bpStr, pulseStr, catStr, armPostureStr, notesStr]
                    let catColor = color(for: reading.category)

                    var x = margin + 6
                    for (colIndex, col) in columns.enumerated() {
                        let padRight: CGFloat = (colIndex == columns.count - 1) ? 10 : 6
                        let cellW = max(20, col.width - padRight)

                        let font: UIFont
                        let fgColor: UIColor
                        switch colIndex {
                        case 1:
                            font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
                            fgColor = slatePrimary
                        case 2:
                            font = .monospacedDigitSystemFont(ofSize: 9, weight: .regular)
                            fgColor = slateSecondary
                        case 3:
                            font = .systemFont(ofSize: 8.8, weight: .semibold)
                            fgColor = catColor
                        default:
                            font = .systemFont(ofSize: 8.6, weight: .regular)
                            fgColor = slateSecondary
                        }

                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: font,
                            .foregroundColor: fgColor,
                            .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                        ]
                        rowValues[colIndex].draw(
                            in: CGRect(x: x, y: cursorY + 6, width: cellW, height: 14),
                            withAttributes: attrs
                        )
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

            // 6. Medical Disclaimer Box
            cursorY += 16
            ensureSpace(74)
            let disclaimerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 66)
            let disclaimerPath = UIBezierPath(roundedRect: disclaimerRect, cornerRadius: 8)
            warningBg.setFill()
            disclaimerPath.fill()
            warningBorder.setStroke()
            disclaimerPath.lineWidth = 0.8
            disclaimerPath.stroke()

            let disclaimerTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                .foregroundColor: slatePrimary,
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Medical Disclaimer", locale: locale).draw(
                in: CGRect(x: disclaimerRect.minX + 10, y: disclaimerRect.minY + 7, width: contentWidth - 20, height: 12),
                withAttributes: disclaimerTitleAttrs
            )

            let disclaimerBodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8, weight: .regular),
                .foregroundColor: slateSecondary,
                .paragraphStyle: leftWrapStyle
            ]
            let disclaimerBody = L10n.tr(
                "PulseLog is a personal blood pressure logbook and informational companion—not a medical device. Readings are entered by the user from an external blood pressure cuff. Always consult a qualified healthcare professional before making medical or medication decisions.",
                locale: locale
            )
            disclaimerBody.draw(
                in: CGRect(x: disclaimerRect.minX + 10, y: disclaimerRect.minY + 21, width: contentWidth - 20, height: 40),
                withAttributes: disclaimerBodyAttrs
            )

            // Final page footer
            drawFooter(on: context.cgContext)
        }
        #else
        return Data()
        #endif
    }

    public static func writeDoctorPDFFile(
        readings: [BPReading],
        profileName: String,
        rangeTitle: String,
        targetSystolic: Int = 120,
        targetDiastolic: Int = 80,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        guard !readings.isEmpty else {
            throw BPExportError.noReadingsToExport
        }
        let data = makeDoctorPDFData(
            readings: readings,
            profileName: profileName,
            rangeTitle: rangeTitle,
            targetSystolic: targetSystolic,
            targetDiastolic: targetDiastolic,
            locale: locale
        )
        let filename = "PulseLog-Doctor-Report-\(fileDateStamp()).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Helpers

    private static func escapeCSVField(_ raw: String, guardFormula: Bool) -> String {
        var value = raw
        if guardFormula, let firstNonSpace = value.trimmingCharacters(in: .whitespaces).first {
            let dangerousPrefixes: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
            if dangerousPrefixes.contains(firstNonSpace) || (value.first.map { dangerousPrefixes.contains($0) } ?? false) {
                value = "'" + value
            }
        }
        let needsQuotes = value.contains(",")
            || value.contains("\"")
            || value.contains("\n")
            || value.contains("\r")
        if needsQuotes {
            let doubled = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(doubled)\""
        }
        return value
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
