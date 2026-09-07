import SwiftUI
import SwiftData

@main
struct DocScanApp: App {
    var body: some Scene {
        WindowGroup {
            DocumentGalleryView()
        }
        .modelContainer(for: ScannedDocument.self)
    }
}
