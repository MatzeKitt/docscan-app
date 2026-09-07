import SwiftUI
import SwiftData
import PDFKit

/// Views a single document and hosts its edit actions: rename, page add/remove, share, delete.
struct DocumentDetailView: View {
    @Bindable var document: ScannedDocument

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var isRenaming = false
    @State private var isEditingPages = false
    @State private var renameText = ""
    @State private var pdfReloadToken = UUID()

    var body: some View {
        PDFKitView(url: document.fileURL, reloadToken: pdfReloadToken)
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(document.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: document.fileURL, preview: SharePreview(document.title)) {
                        Label(String(localized: "Share"), systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            renameText = document.title
                            isRenaming = true
                        } label: {
                            Label(String(localized: "Rename"), systemImage: "pencil")
                        }
                        Button {
                            isEditingPages = true
                        } label: {
                            Label(String(localized: "Edit pages"), systemImage: "photo.on.rectangle.angled")
                        }
                        Divider()
                        Button(role: .destructive) {
                            delete()
                        } label: {
                            Label(String(localized: "Delete"), systemImage: "trash")
                        }
                    } label: {
                        Label(String(localized: "More"), systemImage: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $isEditingPages) {
                PageEditorView(document: document) {
                    pdfReloadToken = UUID()
                }
            }
            .alert(String(localized: "Rename document"), isPresented: $isRenaming) {
                TextField(String(localized: "File name"), text: $renameText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(String(localized: "Cancel"), role: .cancel) {}
                Button(String(localized: "Save")) { rename() }
            } message: {
                Text("Enter a new file name.")
            }
    }

    private func rename() {
        let stem = FileNamer.sanitizeStem(renameText)
        guard let newFileName = try? DocumentStore.shared.rename(fileName: document.fileName, to: stem) else { return }
        document.fileName = newFileName
        document.title = (newFileName as NSString).deletingPathExtension
        try? modelContext.save()
    }

    private func delete() {
        DocumentStore.shared.delete(fileName: document.fileName)
        modelContext.delete(document)
        try? modelContext.save()
        dismiss()
    }
}

/// Add / remove pages of a document, then persist the edited PDF.
private struct PageEditorView: View {
    @Bindable var document: ScannedDocument
    /// Called after the edited PDF is persisted so the preview can reload.
    var onSaved: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var pdf = PDFDocument()
    @State private var thumbnails: [UIImage] = []
    @State private var isScanning = false

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Array(thumbnails.enumerated()), id: \.offset) { index, image in
                        pageThumbnail(image, index: index)
                    }
                }
                .padding()
            }
            .navigationTitle(Text("Edit pages"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(String(localized: "Add pages"), systemImage: "plus") {
                        isScanning = true
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save")) { save() }
                        .disabled(pdf.pageCount == 0)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $isScanning) {
                DocumentScannerView { images in
                    isScanning = false
                    appendPages(images)
                }
                .ignoresSafeArea()
            }
            .onAppear(perform: loadDocument)
        }
    }

    private func pageThumbnail(_ image: UIImage, index: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color(.separator).opacity(0.5))
                )
            Button {
                removePage(at: index)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .red)
            }
            .padding(4)
            .disabled(thumbnails.count <= 1)
        }
    }

    private func loadDocument() {
        pdf = PDFDocument(url: document.fileURL) ?? PDFDocument()
        rebuildThumbnails()
    }

    private func rebuildThumbnails() {
        thumbnails = (0..<pdf.pageCount).compactMap { index in
            guard let page = pdf.page(at: index) else { return nil }
            let bounds = page.bounds(for: .mediaBox)
            let scale = min(240 / max(bounds.width, 1), 240 / max(bounds.height, 1), 1)
            let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
            return page.thumbnail(of: size, for: .mediaBox)
        }
    }

    private func removePage(at index: Int) {
        guard index < pdf.pageCount, pdf.pageCount > 1 else { return }
        pdf.removePage(at: index)
        rebuildThumbnails()
    }

    private func appendPages(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        for image in images {
            if let page = PDFBuilder.pdfPage(from: image) {
                pdf.insert(page, at: pdf.pageCount)
            }
        }
        rebuildThumbnails()
    }

    private func save() {
        guard let data = pdf.dataRepresentation() else { return }
        try? DocumentStore.shared.overwrite(pdf: data, fileName: document.fileName)
        document.pageCount = pdf.pageCount
        document.thumbnailData = PDFBuilder.thumbnail(from: pdf)
        try? modelContext.save()
        onSaved()
        dismiss()
    }
}
