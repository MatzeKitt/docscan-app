import Foundation
import NaturalLanguage
import FoundationModels

/// Structured result the on-device model fills in (guided generation).
/// Must be non-private: the `@Generable` macro emits code in a separate file.
@Generable
struct ExtractedDocumentInfo {
    @Guide(description: "The document's own date in strict yyyy-MM-dd form, or an empty string if none is present.")
    var date: String
    @Guide(description: "A short document type label in the document's own language, e.g. Rechnung, Invoice, Kontoauszug, Contract. Empty if unclear.")
    var documentType: String
    @Guide(description: "The sender or issuing organization/person (correspondent), in the document's own language. Empty if unclear.")
    var correspondent: String
}

/// Extracted document fields used to build a file name.
struct DocumentMetadata {
    var date: Date?
    var documentType: String?
    var correspondent: String?

    static let empty = DocumentMetadata(date: nil, documentType: nil, correspondent: nil)
}

/// Derives (date, type, correspondent) from OCR text.
/// Prefers the on-device Apple Intelligence model; falls back to
/// NSDataDetector + NaturalLanguage + keyword heuristics when unavailable.
enum DocumentMetadataService {
    /// Cap on text handed to either path — headers/footers carry the signal.
    private static let maxCharacters = 4000

    static func metadata(for rawText: String) async -> DocumentMetadata {
        let text = String(rawText.prefix(maxCharacters))
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .empty
        }

        if case .available = SystemLanguageModel.default.availability,
           let llm = await modelMetadata(for: text) {
            return llm
        }
        return heuristicMetadata(for: text)
    }

    // MARK: - Apple Intelligence path

    private static func modelMetadata(for text: String) async -> DocumentMetadata? {
        let instructions = """
        You extract filing metadata from the OCR text of a single scanned document. \
        Identify the document's date, its type, and the correspondent (the sender or \
        issuing organization). Keep values concise. Leave a field empty when it is not \
        clearly present. Never invent information.
        """
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: "OCR text:\n\n\(text)",
                generating: ExtractedDocumentInfo.self
            )
            let info = response.content
            return DocumentMetadata(
                date: parseISODate(info.date),
                documentType: cleaned(info.documentType),
                correspondent: cleaned(info.correspondent)
            )
        } catch {
            return nil
        }
    }

    // MARK: - Heuristic fallback

    private static func heuristicMetadata(for text: String) -> DocumentMetadata {
        DocumentMetadata(
            date: detectDate(in: text),
            documentType: detectType(in: text),
            correspondent: detectCorrespondent(in: text)
        )
    }

    private static func detectDate(in text: String) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        // The first well-formed date on a document is usually the issue date.
        return detector.firstMatch(in: text, range: range)?.date
    }

    /// Bilingual (de/en) keyword → type-label map, first match wins.
    private static let typeKeywords: [(needles: [String], label: String)] = [
        (["rechnung", "invoice"], "Rechnung"),
        (["quittung", "receipt", "beleg"], "Quittung"),
        (["kontoauszug", "bank statement", "statement"], "Kontoauszug"),
        (["vertrag", "contract", "agreement"], "Vertrag"),
        (["mahnung", "reminder", "overdue"], "Mahnung"),
        (["angebot", "quote", "quotation", "offer"], "Angebot"),
        (["lieferschein", "delivery note"], "Lieferschein"),
        (["gehaltsabrechnung", "lohnabrechnung", "payslip", "pay slip"], "Gehaltsabrechnung"),
        (["brief", "letter"], "Brief"),
    ]

    private static func detectType(in text: String) -> String? {
        let lower = text.lowercased()
        for entry in typeKeywords where entry.needles.contains(where: lower.contains) {
            return entry.label
        }
        return nil
    }

    private static func detectCorrespondent(in text: String) -> String? {
        // Prefer an organization name; fall back to a personal name.
        if let org = firstNamedEntity(in: text, tag: .organizationName) { return org }
        return firstNamedEntity(in: text, tag: .personalName)
    }

    private static func firstNamedEntity(in text: String, tag: NLTag) -> String? {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        var found: String?
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .nameType,
            options: [.omitWhitespace, .omitPunctuation, .joinNames]
        ) { entityTag, range in
            if entityTag == tag {
                found = String(text[range])
                return false
            }
            return true
        }
        return found
    }

    // MARK: - Helpers

    private static let isoFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func parseISODate(_ string: String) -> Date? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return isoFormatter.date(from: trimmed)
    }

    private static func cleaned(_ string: String) -> String? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
