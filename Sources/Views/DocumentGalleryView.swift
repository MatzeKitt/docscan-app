import SwiftUI
import SwiftData

/// Root screen: a list of scanned documents with a multi-select mode that
/// supports batch share and batch delete.
struct DocumentGalleryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ScannedDocument.createdAt, order: .reverse) private var documents: [ScannedDocument]

    @State private var isScanning = false
    @State private var reviewPages: ReviewPages?

    @State private var isSelecting = false
    @State private var selection: Set<UUID> = []

    @State private var showDeleteConfirmation = false
    @State private var shareItems: ShareItems?
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if documents.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle(Text("DocScan"))
            .navigationDestination(for: ScannedDocument.self) { document in
                DocumentDetailView(document: document)
            }
            .toolbar { toolbarContent }
            .safeAreaInset(edge: .bottom) {
                if isSelecting { selectionBar } else { scanButton }
            }
            .fullScreenCover(isPresented: $isScanning) {
                DocumentScannerView { images in
                    isScanning = false
                    if !images.isEmpty { reviewPages = ReviewPages(images: images) }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(item: $reviewPages) { item in
                ScanReviewView(pages: item.images)
            }
            .confirmationDialog(
                deleteConfirmationTitle,
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button(String(localized: "Delete"), role: .destructive) { deleteSelected() }
                Button(String(localized: "Cancel"), role: .cancel) {}
            }
            .sheet(item: $shareItems) { items in
                DocumentShareSheet(
                    itemSources: items.documents.map { document in
                        DocumentShareItemSource(
                            url: document.fileURL,
                            title: shareTitle(count: items.documents.count),
                            icon: document.thumbnailData.flatMap(UIImage.init(data:))
                        )
                    }
                ) { completed in
                    shareItems = nil
                    if completed && isSelecting { endSelection() }
                }
            }
            #if DEBUG
            .task { await runLaunchAutomationIfNeeded() }
            #endif
        }
    }

    #if DEBUG
    /// Test hooks driven by launch arguments (the simulator has no camera and this
    /// environment cannot synthesize UI taps):
    ///   -seedSample N   headlessly runs the real scan→OCR→metadata→naming→save pipeline N times
    ///   -selectAll      enters selection mode with everything selected
    private func runLaunchAutomationIfNeeded() async {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "-seedSample"), documents.isEmpty {
            let count = (idx + 1 < args.count ? Int(args[idx + 1]) : nil) ?? 1
            for _ in 0..<count { await seedSampleDocument() }
        }
        if args.contains("-selectAll") {
            isSelecting = true
            selection = Set(documents.map(\.id))
        }
        if args.contains("-reviewSample") {
            reviewPages = ReviewPages(images: [SampleDocument.makeImage()])
        }
    }

    /// Headless equivalent of the scan → review → save flow, for seeding.
    private func seedSampleDocument() async {
        let pages = [SampleDocument.makeImage()]
        let built = PDFBuilder.makePDF(from: pages)
        let text = await DocumentTextExtractor.extractText(from: pages)
        let metadata = await DocumentMetadataService.metadata(for: text)
        let stem = FileNamer.sanitizeStem(FileNamer.fileNameStem(from: metadata))
        guard let fileName = try? DocumentStore.shared.write(pdf: built.data, baseName: stem) else { return }
        let document = ScannedDocument(
            title: (fileName as NSString).deletingPathExtension,
            fileName: fileName,
            pageCount: built.pageCount,
            thumbnailData: built.thumbnail,
            documentDate: metadata.date,
            documentType: metadata.documentType,
            correspondent: metadata.correspondent
        )
        modelContext.insert(document)
        try? modelContext.save()
    }
    #endif

    // MARK: - List & empty state

    private var list: some View {
        List(selection: $selection) {
            ForEach(documents, id: \.id) { document in
                NavigationLink(value: document) {
                    DocumentRow(document: document)
                }
                // Swipe left → delete, swipe right → share. Disabled while in
                // multi-select mode, where the bottom bar drives those actions.
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    if !isSelecting {
                        Button(role: .destructive) {
                            delete(document)
                        } label: {
                            Label(String(localized: "Delete"), systemImage: "trash")
                        }
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    if !isSelecting {
                        Button {
                            shareItems = ShareItems(documents: [document])
                        } label: {
                            Label(String(localized: "Share"), systemImage: "square.and.arrow.up")
                        }
                        .tint(.accentColor)
                    }
                }
            }
        }
        .listStyle(.plain)
        // Selection mode reuses the system edit mode: taps toggle selection
        // circles instead of navigating.
        .environment(\.editMode, .constant(isSelecting ? .active : .inactive))
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(String(localized: "No documents yet"), systemImage: "doc.viewfinder")
        } description: {
            Text("Tap Scan to capture your first document.")
        }
    }

    /// Prominent scan action, centered at the bottom of the screen.
    private var scanButton: some View {
        HStack {
            Spacer()
            Button {
                startScan()
            } label: {
                Image(systemName: "doc.viewfinder")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 68, height: 68)
                    .background(Circle().fill(Color.accentColor))
                    .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
            }
            .accessibilityLabel(Text("Scan"))
            Spacer()
        }
        .padding(.bottom, 8)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(allSelected ? String(localized: "Deselect All") : String(localized: "Select All")) {
                    if allSelected { selection.removeAll() }
                    else { selection = Set(documents.map(\.id)) }
                }
            }
            ToolbarItem(placement: .principal) {
                Text("\(selection.count) selected")
                    .font(.headline)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(String(localized: "Done")) { endSelection() }
            }
        } else {
            if !documents.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Button(String(localized: "Select")) { isSelecting = true }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(String(localized: "Settings"), systemImage: "gearshape") { showSettings = true }
            }
        }
    }

    private var selectionBar: some View {
        HStack {
            Button {
                shareItems = ShareItems(documents: selectedDocuments)
            } label: {
                Label(String(localized: "Share"), systemImage: "square.and.arrow.up")
            }
            .disabled(selection.isEmpty)

            Spacer()

            Button(role: .destructive) {
                showDeleteConfirmation = true
            } label: {
                Label(String(localized: "Delete"), systemImage: "trash")
            }
            .disabled(selection.isEmpty)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 12)
        .background(.bar)
    }

    // MARK: - Actions

    private var allSelected: Bool {
        !documents.isEmpty && selection.count == documents.count
    }

    private var deleteConfirmationTitle: String {
        let count = selection.count
        return String(localized: "Delete \(count) document(s)?")
    }

    /// Header shown atop the share sheet, e.g. "1 document" / "3 documents".
    /// Using the count (rather than a document's title) keeps the sheet instant,
    /// since a real title can require text extraction.
    private func shareTitle(count: Int) -> String {
        count == 1
            ? String(localized: "1 document")
            : String(localized: "\(count) documents")
    }

    private func startScan() {
        isScanning = true
    }

    private func endSelection() {
        isSelecting = false
        selection.removeAll()
    }

    private var selectedDocuments: [ScannedDocument] {
        documents.filter { selection.contains($0.id) }
    }

    private func deleteSelected() {
        for document in selectedDocuments {
            DocumentStore.shared.delete(fileName: document.fileName)
            modelContext.delete(document)
        }
        try? modelContext.save()
        endSelection()
    }

    private func delete(_ document: ScannedDocument) {
        DocumentStore.shared.delete(fileName: document.fileName)
        modelContext.delete(document)
        try? modelContext.save()
    }
}

/// Wrapper so scanned pages drive an `.sheet(item:)` presenting the review screen.
private struct ReviewPages: Identifiable {
    let id = UUID()
    let images: [UIImage]
}

/// Wrapper so the documents being shared drive an `.sheet(item:)`, covering both
/// the single swipe-to-share and the multi-select share bar.
private struct ShareItems: Identifiable {
    let id = UUID()
    let documents: [ScannedDocument]
}

#if DEBUG
/// Renders a sample document image (with real text) so the OCR → metadata →
/// naming pipeline can be exercised on the simulator, where the camera is absent.
enum SampleDocument {
    static func makeImage() -> UIImage {
        let size = CGSize(width: 1240, height: 1754) // ~A4 @ 150dpi
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let lines: [(String, CGFloat, UIColor)] = [
                ("Acme GmbH", 64, .black),
                ("Musterstraße 12, 10115 Berlin", 30, .darkGray),
                ("", 20, .black),
                ("RECHNUNG", 52, .black),
                ("Rechnungsnummer: 2026-0042", 30, .black),
                ("Datum: 2026-07-06", 30, .black),
                ("", 20, .black),
                ("Position: Beratungsleistung", 30, .darkGray),
                ("Betrag: 1.190,00 EUR", 30, .darkGray),
            ]

            var y: CGFloat = 120
            for (text, fontSize, color) in lines {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: fontSize, weight: .regular),
                    .foregroundColor: color,
                ]
                (text as NSString).draw(at: CGPoint(x: 100, y: y), withAttributes: attrs)
                y += fontSize + 24
            }
        }
    }
}
#endif
