import XCTest
@testable import BlemmiCore

final class SessionHistoryStoreTests: XCTestCase {
    func testAppendLoadStatsAndClearRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BlemmiTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SessionHistoryStore(fileURL: tempDir.appendingPathComponent("history.json"))
        XCTAssertTrue(store.load().isEmpty)

        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        let first = SessionRecord(
            task: "Draft chapter",
            startedAt: t0,
            endedAt: t0.addingTimeInterval(1500),
            plannedSeconds: 1500,
            focusedSeconds: 1200,
            distractedSeconds: 300,
            distractionCount: 3,
            completedFullDuration: true,
            strictness: .vow
        )
        let second = SessionRecord(
            task: "Fix bug",
            startedAt: t0.addingTimeInterval(3600),
            endedAt: t0.addingTimeInterval(4500),
            plannedSeconds: 900,
            focusedSeconds: 900,
            distractedSeconds: 0,
            distractionCount: 0,
            completedFullDuration: true,
            strictness: .normal
        )

        try store.append(first)
        try store.append(second)

        // Verify local history file uses owner-only 0600 permissions
        let attrs = try FileManager.default.attributesOfItem(atPath: store.fileURL.path)
        let posix = (attrs[.posixPermissions] as? NSNumber)?.intValue
        XCTAssertEqual(posix, 0o600)

        let loaded = store.load()
        XCTAssertEqual(loaded.count, 2)
        XCTAssertEqual(loaded[0].task, "Fix bug")
        XCTAssertEqual(loaded[1].task, "Draft chapter")
        XCTAssertEqual(loaded[1].focusPercentage, 80)
        XCTAssertEqual(loaded[0].focusPercentage, 100)

        let stats = FocusStats(records: loaded)
        XCTAssertEqual(stats.totalSessions, 2)
        XCTAssertEqual(stats.completedSessions, 2)
        XCTAssertEqual(stats.totalFocusedMinutes, 35)
        XCTAssertEqual(stats.totalDistractionsRepelled, 3)
        XCTAssertEqual(stats.averageFocusPercentage, 88)

        try store.clear()
        XCTAssertTrue(store.load().isEmpty)
    }

    func testSourceCodeContainsNoCloudOrNetworkCalls() throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repoRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourcesDir = repoRoot.appendingPathComponent("Sources")

        let forbiddenTokens = ["URLSession", "NSUbiquitousKeyValueStore", "CloudKit", "CKContainer", "NWConnection"]
        let enumerator = FileManager.default.enumerator(at: sourcesDir, includingPropertiesForKeys: nil)
        var checkedSwiftFiles = 0

        while let fileURL = enumerator?.nextObject() as? URL {
            guard fileURL.pathExtension == "swift" else { continue }
            checkedSwiftFiles += 1
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            for token in forbiddenTokens {
                XCTAssertFalse(
                    content.contains(token),
                    "Unexpected cloud/network token '\(token)' found in \(fileURL.lastPathComponent)"
                )
            }
        }
        XCTAssertGreaterThan(checkedSwiftFiles, 0)
    }
}
