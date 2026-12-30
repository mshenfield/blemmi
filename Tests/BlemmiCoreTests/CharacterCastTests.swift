import XCTest
@testable import BlemmiCore

final class CharacterCastTests: XCTestCase {
    func testAllCharactersHaveValidMetadataAndQuips() {
        XCTAssertEqual(CharacterID.allCases.count, 22)
        for character in CharacterID.allCases {
            XCTAssertFalse(character.displayName.isEmpty)
            XCTAssertFalse(character.note.isEmpty)
            XCTAssertFalse(character.quips.isEmpty, "Missing quips for \(character.rawValue)")
            for line in character.quips {
                XCTAssertLessThanOrEqual(line.count, 40, "Keep lines terse: \(line)")
            }
        }
        // Only Blemmyes and Carrier Angel are active now
        let kinds = Set(CharacterID.allCases.map(\.kind))
        XCTAssertEqual(kinds, [.blemmye, .angel])
        XCTAssertEqual(CharacterID.chillIdleLoops.count, 3)
    }

    func testAllBundledSpriteFilesExistInRepository() {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let spritesDir = packageRoot.appendingPathComponent("Sources/BlemmiApp/Resources/Sprites")

        for character in CharacterID.allCases {
            let fileURL = spritesDir.appendingPathComponent("\(character.spriteName).png")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: fileURL.path),
                "Missing bundled sprite PNG: \(fileURL.path)"
            )
        }
    }
}
