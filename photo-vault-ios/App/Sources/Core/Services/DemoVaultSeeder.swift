import CryptoKit
import Foundation
import PDFKit
import SwiftData
import UIKit

public enum DemoVaultSeeder {
    @MainActor
    @discardableResult
    public static func seedPrimaryDemoIfNeeded(
        into context: ModelContext,
        key: SymmetricKey,
        locale: Locale = L10n.activeLocale,
        cryptoService: VaultCryptoService = .shared,
        forceReset: Bool = false
    ) -> Int {
        let existingItems = (try? context.fetch(FetchDescriptor<VaultItem>())) ?? []
        let primaryItems = existingItems.filter { $0.vaultScope == .primary }

        if forceReset {
            for item in primaryItems where item.isDemo {
                cryptoService.deleteFiles(for: item)
                context.delete(item)
            }
            let existingAlbums = (try? context.fetch(FetchDescriptor<VaultAlbum>())) ?? []
            for album in existingAlbums where album.vaultScope == .primary && album.isDemo {
                context.delete(album)
            }
            try? context.save()
        } else if !primaryItems.isEmpty {
            return 0
        }

        let idsAlbum = VaultAlbum(
            name: L10n.tr("IDs & Travel", locale: locale),
            iconName: "person.text.rectangle.fill",
            colorHex: "#0284C7",
            vaultScope: .primary,
            sortOrder: 0,
            isDemo: true
        )
        let financeAlbum = VaultAlbum(
            name: L10n.tr("Banking & Receipts", locale: locale),
            iconName: "creditcard.fill",
            colorHex: "#10B981",
            vaultScope: .primary,
            sortOrder: 1,
            isDemo: true
        )
        context.insert(idsAlbum)
        context.insert(financeAlbum)

        var inserted = 0

        if let cardImage = renderSampleCard(
            title: L10n.tr("Passport Backup Card", locale: locale),
            subtitle: L10n.tr("AES-256-GCM Encrypted Sample", locale: locale),
            accent: UIColor(red: 0.008, green: 0.518, blue: 0.780, alpha: 1),
            badge: "ID-9482"
        ), let jpeg = cardImage.jpegData(compressionQuality: 0.9) {
            let itemID = UUID()
            let thumb = MediaImportService.makeImageThumbnailData(from: cardImage)
            if let files = try? cryptoService.saveEncryptedMedia(
                blobData: jpeg,
                thumbnailData: thumb,
                itemID: itemID,
                scope: .primary,
                key: key
            ) {
                let item = VaultItem(
                    id: itemID,
                    title: L10n.tr("Passport Copy (Sample)", locale: locale),
                    notes: L10n.tr("Encrypted sample image stored with FileProtectionType.complete.", locale: locale),
                    mediaKind: .photo,
                    vaultScope: .primary,
                    encryptedBlobFileName: files.blobFileName,
                    encryptedThumbnailFileName: files.thumbnailFileName,
                    originalExtension: "jpg",
                    byteSize: Int64(jpeg.count),
                    pixelWidth: Int(cardImage.size.width),
                    pixelHeight: Int(cardImage.size.height),
                    isFavorite: true,
                    isDemo: true,
                    createdAt: Date().addingTimeInterval(-3600 * 5),
                    album: idsAlbum
                )
                context.insert(item)
                inserted += 1
            }
        }

        if let receiptImage = renderSampleCard(
            title: L10n.tr("Hardware Recovery Key", locale: locale),
            subtitle: L10n.tr("Zero-Server Local Vault Sample", locale: locale),
            accent: UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1),
            badge: "VAULT-01"
        ), let jpeg = receiptImage.jpegData(compressionQuality: 0.9) {
            let itemID = UUID()
            let thumb = MediaImportService.makeImageThumbnailData(from: receiptImage)
            if let files = try? cryptoService.saveEncryptedMedia(
                blobData: jpeg,
                thumbnailData: thumb,
                itemID: itemID,
                scope: .primary,
                key: key
            ) {
                let item = VaultItem(
                    id: itemID,
                    title: L10n.tr("Recovery Backup Note (Sample)", locale: locale),
                    notes: L10n.tr("Protected behind PBKDF2-HMAC-SHA256 PIN derivation.", locale: locale),
                    mediaKind: .photo,
                    vaultScope: .primary,
                    encryptedBlobFileName: files.blobFileName,
                    encryptedThumbnailFileName: files.thumbnailFileName,
                    originalExtension: "jpg",
                    byteSize: Int64(jpeg.count),
                    pixelWidth: Int(receiptImage.size.width),
                    pixelHeight: Int(receiptImage.size.height),
                    isFavorite: false,
                    isDemo: true,
                    createdAt: Date().addingTimeInterval(-3600 * 2),
                    album: financeAlbum
                )
                context.insert(item)
                inserted += 1
            }
        }

        let pdfData = renderSamplePDF(locale: locale)
        if let pdfDoc = PDFDocument(data: pdfData) {
            let itemID = UUID()
            let thumb = MediaImportService.makePDFThumbnailData(from: pdfDoc)
            if let files = try? cryptoService.saveEncryptedMedia(
                blobData: pdfData,
                thumbnailData: thumb,
                itemID: itemID,
                scope: .primary,
                key: key
            ) {
                let item = VaultItem(
                    id: itemID,
                    title: L10n.tr("Encrypted Tax Summary (Sample)", locale: locale),
                    notes: L10n.tr("Sample encrypted PDF document viewable offline inside AegisVault.", locale: locale),
                    mediaKind: .pdf,
                    vaultScope: .primary,
                    encryptedBlobFileName: files.blobFileName,
                    encryptedThumbnailFileName: files.thumbnailFileName,
                    originalExtension: "pdf",
                    byteSize: Int64(pdfData.count),
                    pixelWidth: pdfDoc.pageCount,
                    pixelHeight: 0,
                    isFavorite: false,
                    isDemo: true,
                    createdAt: Date().addingTimeInterval(-3600),
                    album: financeAlbum
                )
                context.insert(item)
                inserted += 1
            }
        }

        try? context.save()
        return inserted
    }

    @MainActor
    @discardableResult
    public static func seedDecoySamplesIfEmpty(
        into context: ModelContext,
        key: SymmetricKey,
        locale: Locale = L10n.activeLocale,
        cryptoService: VaultCryptoService = .shared
    ) -> Int {
        let existingItems = (try? context.fetch(FetchDescriptor<VaultItem>())) ?? []
        guard existingItems.filter({ $0.vaultScope == .decoy }).isEmpty else {
            return 0
        }

        let coffeeAlbum = VaultAlbum(
            name: L10n.tr("Travel Snapshots", locale: locale),
            iconName: "photo.on.rectangle.angled",
            colorHex: "#F59E0B",
            vaultScope: .decoy,
            sortOrder: 0,
            isDemo: true
        )
        context.insert(coffeeAlbum)

        var inserted = 0
        if let scenic = renderSampleCard(
            title: L10n.tr("Weekend Coffee", locale: locale),
            subtitle: L10n.tr("Morning Espresso Notes", locale: locale),
            accent: UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1),
            badge: "DECOY"
        ), let jpeg = scenic.jpegData(compressionQuality: 0.9) {
            let itemID = UUID()
            let thumb = MediaImportService.makeImageThumbnailData(from: scenic)
            if let files = try? cryptoService.saveEncryptedMedia(
                blobData: jpeg,
                thumbnailData: thumb,
                itemID: itemID,
                scope: .decoy,
                key: key
            ) {
                let item = VaultItem(
                    id: itemID,
                    title: L10n.tr("Cafe Receipt Snapshot", locale: locale),
                    notes: "",
                    mediaKind: .photo,
                    vaultScope: .decoy,
                    encryptedBlobFileName: files.blobFileName,
                    encryptedThumbnailFileName: files.thumbnailFileName,
                    originalExtension: "jpg",
                    byteSize: Int64(jpeg.count),
                    pixelWidth: Int(scenic.size.width),
                    pixelHeight: Int(scenic.size.height),
                    isFavorite: false,
                    isDemo: true,
                    album: coffeeAlbum
                )
                context.insert(item)
                inserted += 1
            }
        }

        try? context.save()
        return inserted
    }

    private static func renderSampleCard(
        title: String,
        subtitle: String,
        accent: UIColor,
        badge: String
    ) -> UIImage? {
        let size = CGSize(width: 960, height: 640)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let bg = UIColor(red: 0.06, green: 0.09, blue: 0.14, alpha: 1)
            bg.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let cardRect = CGRect(x: 48, y: 48, width: size.width - 96, height: size.height - 96)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 36)
            UIColor(red: 0.10, green: 0.15, blue: 0.22, alpha: 1).setFill()
            path.fill()
            accent.withAlphaComponent(0.6).setStroke()
            path.lineWidth = 4
            path.stroke()

            let pillRect = CGRect(x: 92, y: 96, width: 170, height: 42)
            let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: 21)
            accent.withAlphaComponent(0.22).setFill()
            pillPath.fill()

            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 20, weight: .bold),
                .foregroundColor: accent
            ]
            badge.draw(in: CGRect(x: 112, y: 105, width: 140, height: 28), withAttributes: badgeAttrs)

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 42, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            title.draw(in: CGRect(x: 92, y: 200, width: 760, height: 110), withAttributes: titleAttrs)

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .medium),
                .foregroundColor: UIColor(white: 0.78, alpha: 1)
            ]
            subtitle.draw(in: CGRect(x: 92, y: 280, width: 760, height: 70), withAttributes: subAttrs)

            let footerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 18, weight: .semibold),
                .foregroundColor: UIColor(white: 0.55, alpha: 1)
            ]
            "AegisVault · AES-256-GCM · Local Sandbox"
                .draw(in: CGRect(x: 92, y: 500, width: 760, height: 32), withAttributes: footerAttrs)
        }
    }

    private static func renderSamplePDF(locale: Locale) -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 26, weight: .bold),
                .foregroundColor: UIColor(red: 0.008, green: 0.518, blue: 0.780, alpha: 1)
            ]
            L10n.tr("AegisVault Encrypted Sample Document", locale: locale)
                .draw(in: CGRect(x: 48, y: 56, width: 516, height: 40), withAttributes: headerAttrs)

            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .regular),
                .foregroundColor: UIColor.darkGray
            ]
            L10n.tr("This sample PDF is stored encrypted inside your app sandbox with AES-256-GCM and iOS FileProtectionType.complete. It can be viewed offline and included in password-protected .aegisvault backups.", locale: locale)
                .draw(in: CGRect(x: 48, y: 112, width: 516, height: 140), withAttributes: bodyAttrs)
        }
    }
}
