import SwiftUI
import SwiftData

/// Post-scan step: builds the PDF, runs auto-detection, and lets the user
/// confirm or edit the suggested file name before the document is saved.
struct ScanReviewView: View {
    let pages: [UIImage]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var fileNameStem: String = ""
    @State private var metadata: DocumentMetadata = .empty
    @State private var isDetecting = true
    @State private var pdfData = Data()
    @State private var pageCount = 0
    @State private var thumbnailData: Data?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        thumbnail
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section {
                    HStack {
                        TextField(String(localized: "File name"), text: $fileNameStem)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Text(verbatim: ".pdf").foregroundStyle(.secondary)
                    }
                    if isDetecting {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Detecting document details…")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("File name")
                } footer: {
                    Text("Automatically suggested from the document. Edit if needed.")
                }

                if !isDetecting {
                    detectedFieldsSection
                }
            }
            .navigationTitle(Text("Review scan"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save")) { save() }
                        .disabled(fileNameStem.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .task { await prepare() }
        }
        .interactiveDismissDisabled(isDetecting)
    }

    @ViewBuilder
    private var detectedFieldsSection: some View {
        Section(String(localized: "Detected")) {
            LabeledContent(String(localized: "Date")) {
                Text(metadata.date.map { $0.formatted(date: .abbreviated, time: .omitted) }
                     ?? String(localized: "Not found"))
            }
            LabeledContent(String(localized: "Type")) {
                Text(metadata.documentType ?? String(localized: "Not found"))
            }
            LabeledContent(String(localized: "Correspondent")) {
                Text(metadata.correspondent ?? String(localized: "Not found"))
            }
        }
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let first = pages.first {
            Image(uiImage: first)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxHeight: 220)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(radius: 3)
        }
    }

    private func prepare() async {
        let built = PDFBuilder.makePDF(from: pages)
        pdfData = built.data
        pageCount = built.pageCount
        thumbnailData = built.thumbnail

        let text = await DocumentTextExtractor.extractText(from: pages)
        let detected = await DocumentMetadataService.metadata(for: text)
        metadata = detected
        fileNameStem = FileNamer.fileNameStem(from: detected)
        isDetecting = false
    }

    private func save() {
        let stem = FileNamer.sanitizeStem(fileNameStem)
        guard let fileName = try? DocumentStore.shared.write(pdf: pdfData, baseName: stem) else { return }
        let document = ScannedDocument(
            title: (fileName as NSString).deletingPathExtension,
            fileName: fileName,
            pageCount: pageCount,
            thumbnailData: thumbnailData,
            documentDate: metadata.date,
            documentType: metadata.documentType,
            correspondent: metadata.correspondent
        )
        modelContext.insert(document)
        try? modelContext.save()
        dismiss()
    }
}
