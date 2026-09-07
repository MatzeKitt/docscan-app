import SwiftUI

/// A single document row in the gallery list: small thumbnail, name, and date taken.
struct DocumentRow: View {
    let document: ScannedDocument

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
                .frame(width: 40, height: 52)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color(.separator).opacity(0.4))
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(document.title)
                    .font(.body)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    /// "Date taken" (capture date) plus the page count.
    private var subtitle: String {
        let date = document.createdAt.formatted(date: .abbreviated, time: .omitted)
        let unit = document.pageCount == 1
            ? String(localized: "page", comment: "Singular page count suffix")
            : String(localized: "pages", comment: "Plural page count suffix")
        return "\(date) · \(document.pageCount) \(unit)"
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let data = document.thumbnailData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Image(systemName: "doc.text")
                .foregroundStyle(.secondary)
        }
    }
}
