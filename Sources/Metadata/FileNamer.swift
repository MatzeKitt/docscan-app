import Foundation

/// Composes and sanitizes a file-name stem from detected metadata,
/// following the scheme `<date>_<document-type>_<correspondent>`.
enum FileNamer {
    /// Locale-independent, sortable date component (YYYYMMDD).
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd"
        return f
    }()

    /// Builds the suggested stem (no extension). Missing fields use localized placeholders.
    static func fileNameStem(from metadata: DocumentMetadata) -> String {
        let date = metadata.date.map(dateFormatter.string(from:))
            ?? String(localized: "undated", comment: "Filename placeholder for a missing document date")
        let type = sanitizeComponent(metadata.documentType)
            ?? String(localized: "Document", comment: "Filename placeholder for a missing document type; capitalized to match natural type labels")
        let correspondent = sanitizeComponent(metadata.correspondent)
            ?? String(localized: "unknown", comment: "Filename placeholder for a missing correspondent")

        return [date, type, correspondent].joined(separator: "_")
    }

    /// Normalizes a single component while keeping its natural case and
    /// language-native letters (e.g. German umlauts): keep alphanumerics,
    /// collapse runs of other characters to a single hyphen, cap length.
    static func sanitizeComponent(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        var result = ""
        var lastWasSeparator = false
        for scalar in value.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                result.unicodeScalars.append(scalar)
                lastWasSeparator = false
            } else if !lastWasSeparator && !result.isEmpty {
                result.append("-")
                lastWasSeparator = true
            }
        }
        while result.hasSuffix("-") { result.removeLast() }
        if result.count > 40 { result = String(result.prefix(40)) }
        while result.hasSuffix("-") { result.removeLast() }
        return result.isEmpty ? nil : result
    }

    /// Sanitizes a whole user-entered stem (may contain the `_` separators).
    static func sanitizeStem(_ value: String) -> String {
        let parts = value.split(separator: "_", omittingEmptySubsequences: true)
            .compactMap { sanitizeComponent(String($0)) }
        let joined = parts.joined(separator: "_")
        return joined.isEmpty ? "document" : joined
    }
}
