import Foundation

/// Owns the on-disk location of scanned PDFs and all file mutations.
/// The `ScannedDocument` model and the views resolve file paths through here so
/// they always agree on where a document lives.
struct DocumentStore: Sendable {
    static let shared = DocumentStore()

    private var fileManager: FileManager { .default }

    /// Directory holding all scan PDFs, created on first access.
    var directory: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Scans", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func url(forFileName fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    /// Writes new PDF data under a unique file name derived from `baseName`.
    /// Returns the file name actually used.
    @discardableResult
    func write(pdf data: Data, baseName: String) throws -> String {
        let fileName = uniqueFileName(for: baseName)
        try data.write(to: url(forFileName: fileName), options: .atomic)
        return fileName
    }

    /// Re-saves edited PDF data over an existing document's file.
    func overwrite(pdf data: Data, fileName: String) throws {
        try data.write(to: url(forFileName: fileName), options: .atomic)
    }

    /// Renames a document's file to a unique name derived from `newBaseName`.
    /// Returns the new file name (unchanged extension `.pdf`).
    @discardableResult
    func rename(fileName current: String, to newBaseName: String) throws -> String {
        let newFileName = uniqueFileName(for: newBaseName, ignoring: current)
        guard newFileName != current else { return current }
        try? fileManager.moveItem(at: url(forFileName: current), to: url(forFileName: newFileName))
        return newFileName
    }

    func delete(fileName: String) {
        try? fileManager.removeItem(at: url(forFileName: fileName))
    }

    // MARK: - Unique naming

    /// Produces a `<base>.pdf` name that does not collide with an existing file,
    /// appending `-2`, `-3`, … as needed. `ignoring` lets a rename keep its own slot.
    func uniqueFileName(for baseName: String, ignoring current: String? = nil) -> String {
        let stem = baseName.isEmpty ? "document" : baseName
        var candidate = "\(stem).pdf"
        var counter = 2
        while candidate != current && fileManager.fileExists(atPath: url(forFileName: candidate).path) {
            candidate = "\(stem)-\(counter).pdf"
            counter += 1
        }
        return candidate
    }
}
