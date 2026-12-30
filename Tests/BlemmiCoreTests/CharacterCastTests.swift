import XCTest
@testable import BlemmiCore

final class CharacterCastTests: XCTestCase {
    func testAllCharactersHaveValidMetadataAndQuips() {
        XCTAssertEqual(CharacterID.allCases.count, 13)
        XCTAssertEqual(CharacterID.blemmyePoses.count, 8)
        XCTAssertEqual(CharacterID.chillIdlePoses.count, 3)
        XCTAssertEqual(CharacterID.monsterPool.count, 5)

        for character in CharacterID.allCases {
            XCTAssertFalse(character.displayName.isEmpty, "Missing display name for \(character)")
            XCTAssertFalse(character.note.isEmpty, "Missing note for \(character)")
            XCTAssertFalse(character.quips.isEmpty, "Missing quips for \(character)")
            XCTAssertFalse(character.spriteName.isEmpty)
        }
    }

    func testAllBundledSpriteFilesExistInRepository() {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repoRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let spritesDir = repoRoot.appendingPathComponent("Sources/BlemmiApp/Resources/Sprites")

        for character in CharacterID.allCases {
            let spriteURL = spritesDir.appendingPathComponent("\(character.spriteName).png")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: spriteURL.path),
                "Missing PNG sprite at \(spriteURL.path)"
            )
        }
    }
}
