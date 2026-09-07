import UIKit
import PDFKit
import VisionKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Builds and manipulates the PDF representation of a scan.
enum PDFBuilder {
    /// Subtle contrast boost applied to every scanned page (1.0 = unchanged).
    private static let contrast: Float = 1.2
    private static let ciContext = CIContext(options: nil)

    /// Renders a completed camera scan into a single multi-page PDF.
    static func makePDF(from scan: VNDocumentCameraScan) -> (data: Data, pageCount: Int, thumbnail: Data?) {
        let images = (0..<scan.pageCount).map { scan.imageOfPage(at: $0) }
        return makePDF(from: images)
    }

    /// Renders images into a single multi-page PDF (each page sized to its image).
    static func makePDF(from images: [UIImage]) -> (data: Data, pageCount: Int, thumbnail: Data?) {
        let document = PDFDocument()
        for (index, image) in images.enumerated() {
            if let page = makePage(from: image) {
                document.insert(page, at: index)
            }
        }
        let data = document.dataRepresentation() ?? Data()
        return (data, document.pageCount, thumbnail(from: document))
    }

    /// Converts scan pages into `PDFPage`s for appending to an existing document.
    static func pdfPages(from scan: VNDocumentCameraScan) -> [PDFPage] {
        (0..<scan.pageCount).compactMap { makePage(from: scan.imageOfPage(at: $0)) }
    }

    static func pdfPage(from image: UIImage) -> PDFPage? {
        makePage(from: image)
    }

    /// Builds a PDF page from an image after applying the contrast boost.
    private static func makePage(from image: UIImage) -> PDFPage? {
        PDFPage(image: enhance(image))
    }

    /// Applies a small contrast increase so scans read crisper.
    private static func enhance(_ image: UIImage) -> UIImage {
        guard let input = CIImage(image: image) else { return image }
        let filter = CIFilter.colorControls()
        filter.inputImage = input
        filter.contrast = contrast
        guard let output = filter.outputImage,
              let cgImage = ciContext.createCGImage(output, from: output.extent) else {
            return image
        }
        return UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
    }

    /// First-page JPEG thumbnail (max 600pt on the long side) for the gallery grid.
    static func thumbnail(from document: PDFDocument, maxDimension: CGFloat = 600) -> Data? {
        guard let page = document.page(at: 0) else { return nil }
        let bounds = page.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        let scale = min(maxDimension / bounds.width, maxDimension / bounds.height, 1)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let image = page.thumbnail(of: size, for: .mediaBox)
        return image.jpegData(compressionQuality: 0.7)
    }
}
