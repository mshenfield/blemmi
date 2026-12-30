import XCTest
@testable import BlemmiCore

final class CharacterCastTests: XCTestCase {
    func testAllCharactersHaveValidMetadataAndQuips() {
        XCTAssertEqual(CharacterID.allCases.count, 27)
        for character in CharacterID.allCases {
            XCTAssertFalse(character.displayName.isEmpty)
            XCTAssertFalse(character.note.isEmpty)
            XCTAssertFalse(character.quips.isEmpty, "Missing quips for \(character.rawValue)")
            for line in character.quips {
                XCTAssertLessThanOrEqual(line.count, 40, "Keep lines terse: \(line)")
            }
        }
        let kinds = Set(CharacterID.allCases.map(\.kind))
        XCTAssertEqual(kinds, [.blemmye, .angel])
    }

    func testSeatedIdleIncludesIntermediateTransitionsAndDesynchronizesMultipleActors() {
        let sequenceSprites = CharacterID.seatedIdleSequence.map(\.sprite)
        XCTAssertTrue(sequenceSprites.contains(.blemmiSeatedRest))
        XCTAssertTrue(sequenceSprites.contains(.blemmiReachScroll))
        XCTAssertTrue(sequenceSprites.contains(.blemmiReachClub))
        XCTAssertTrue(sequenceSprites.contains(.blemmiReachCup))

        // Verify multiple seated Blemmis with different seeds aren't all synced at the same timestamp
        let sampleFrames = (1...6).map { seed in
            CharacterID.seatedIdleFrame(atTime: 2.5, actorSeed: seed * 37)
        }
        XCTAssertGreaterThan(Set(sampleFrames).count, 2, "Multiple seated Blemmis should be desynchronized")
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
