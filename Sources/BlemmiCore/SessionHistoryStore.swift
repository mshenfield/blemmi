import Foundation

/// Persists completed focus sessions to JSON in Application Support (or custom URL for tests).
public final class SessionHistoryStore: @unchecked Sendable {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let folder = appSupport.appendingPathComponent("Blemmi", isDirectory: true)
            self.fileURL = folder.appendingPathComponent("history.json")
        }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func load() -> [SessionRecord] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let records = try decoder.decode([SessionRecord].self, from: data)
            return records.sorted { $0.startedAt > $1.startedAt }
        } catch {
            return []
        }
    }

    public func save(_ records: [SessionRecord]) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let data = try encoder.encode(records)
        try data.write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    @discardableResult
    public func append(_ record: SessionRecord) throws -> [SessionRecord] {
        var existing = load()
        existing.insert(record, at: 0)
        // Keep last 500 sessions to stay lightweight
        if existing.count > 500 {
            existing = Array(existing.prefix(500))
        }
        try save(existing)
        return existing
    }

    public func clear() throws {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
        }
    }
}
