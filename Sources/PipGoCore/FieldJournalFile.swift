import Foundation

struct FieldJournalFile {
    let url: URL

    /// A missing file is a first launch. All other errors must reach the caller.
    func load() throws -> FieldJournal? {
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
        return try JSONDecoder().decode(FieldJournal.self, from: data)
    }

    func save(_ journal: FieldJournal) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(journal)
        #if os(watchOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }
}
