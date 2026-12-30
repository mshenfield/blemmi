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
}
