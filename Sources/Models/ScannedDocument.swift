import Foundation
import SwiftData

/// A scanned document: one multi-page PDF stored on disk plus its metadata.
@Model
final class ScannedDocument {
    /// Stable identity, also used as the on-disk file stem when the title changes.
    var id: UUID
    /// User-facing name (without extension). Mirrors the PDF file name stem.
    var title: String
    var createdAt: Date
    /// Relative PDF file name within the store directory, e.g. "2026-07-06_invoice_acme.pdf".
    var fileName: String
    var pageCount: Int
    /// Small first-page JPEG used for the gallery grid.
    var thumbnailData: Data?

    // Detected metadata — kept for rename/detail and possible re-derivation.
    var documentDate: Date?
    var documentType: String?
    var correspondent: String?

    init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = .now,
        fileName: String,
        pageCount: Int,
        thumbnailData: Data? = nil,
        documentDate: Date? = nil,
        documentType: String? = nil,
        correspondent: String? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.fileName = fileName
        self.pageCount = pageCount
        self.thumbnailData = thumbnailData
        self.documentDate = documentDate
        self.documentType = documentType
        self.correspondent = correspondent
    }

    /// Absolute URL of the backing PDF file.
    var fileURL: URL {
        DocumentStore.shared.url(forFileName: fileName)
    }
}
