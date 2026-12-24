import SwiftUI
import SwiftData

@main
struct DocScanApp: App {
    init() {
        CrashReporter.start()
    }

    var body: some Scene {
        WindowGroup {
            DocumentGalleryView()
        }
        .modelContainer(for: ScannedDocument.self)
    }
}
