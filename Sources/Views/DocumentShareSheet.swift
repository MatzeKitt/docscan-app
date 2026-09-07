import SwiftUI
import UIKit
import LinkPresentation

/// Presents a `UIActivityViewController` for one or more documents.
///
/// Using `UIActivityViewController` directly (instead of `ShareLink`) lets us
/// control the share-sheet header — every item advertises the same title via
/// `LPLinkMetadata`, so multi-document shares read "X documents" instead of the
/// system's generic "Text only" — and gives us a completion callback so the
/// caller can dismiss and leave selection mode once sharing finishes.
struct DocumentShareSheet: UIViewControllerRepresentable {
    let itemSources: [DocumentShareItemSource]
    /// Called when the sheet closes. `completed` is true only when the user
    /// actually shared (not when they cancelled).
    let onFinish: (_ completed: Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: itemSources, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onFinish(completed)
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// A single shareable document that exposes its PDF file URL while presenting a
/// custom header title (and thumbnail icon) in the share sheet.
final class DocumentShareItemSource: NSObject, UIActivityItemSource {
    private let url: URL
    private let title: String
    private let icon: UIImage?

    init(url: URL, title: String, icon: UIImage?) {
        self.url = url
        self.title = title
        self.icon = icon
    }

    func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any {
        url
    }

    func activityViewController(
        _ controller: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any? {
        url
    }

    func activityViewControllerLinkMetadata(_ controller: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.originalURL = url
        if let icon {
            metadata.iconProvider = NSItemProvider(object: icon)
        }
        return metadata
    }
}
