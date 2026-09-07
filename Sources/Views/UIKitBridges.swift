import SwiftUI
import PDFKit

/// Renders a PDF file for full-document preview.
struct PDFKitView: UIViewRepresentable {
    let url: URL
    /// Changes whenever the underlying file is edited in place, forcing a reload
    /// even though `url` stays the same.
    var reloadToken: UUID = UUID()

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .systemBackground
        view.document = PDFDocument(url: url)
        context.coordinator.loadedURL = url
        context.coordinator.loadedToken = reloadToken
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if context.coordinator.loadedURL != url || context.coordinator.loadedToken != reloadToken {
            uiView.document = PDFDocument(url: url)
            context.coordinator.loadedURL = url
            context.coordinator.loadedToken = reloadToken
        }
    }

    final class Coordinator {
        var loadedURL: URL?
        var loadedToken: UUID?
    }
}
