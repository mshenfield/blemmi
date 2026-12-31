import XCTest
@testable import BlemmiCore

final class CharacterCastTests: XCTestCase {
    func testAllCharactersHaveValidMetadataAndQuips() {
        XCTAssertEqual(CharacterID.allCases.count, 61)
        for character in CharacterID.allCases {
            XCTAssertFalse(character.displayName.isEmpty)
            XCTAssertFalse(character.note.isEmpty)
            XCTAssertFalse(character.quips.isEmpty, "Missing quips for \(character.rawValue)")
            for line in character.quips {
                XCTAssertLessThanOrEqual(line.count, 40, "Keep lines terse: \(line)")
            }
        }
        let kinds = Set(CharacterID.allCases.map(\.kind))
        XCTAssertEqual(kinds, [.blemmye, .angel, .candle])
        XCTAssertEqual(SeatedActivity.allCases.count, 3)
        XCTAssertTrue(SeatedActivity.reading.loopSteps.map(\.sprite).contains(.blemmiRead5))
        XCTAssertEqual(AnimationClipID.allCases.count, 14)
        XCTAssertEqual(AnimationClipID.clubSubClips.count, 4)
        XCTAssertEqual(ClickReactionKind.allCases, [.lookUpConcerned, .shakeClub])
    }

    func testDesynchronizedSeatedActorsVaryAcrossSeeds() {
        let frames = (1...8).map { seed in
            CharacterID.desynchronizedSeatedFrame(atTime: 3.0, actorSeed: seed * 37)
        }
        XCTAssertGreaterThan(Set(frames).count, 2, "Multiple seated Blemmis should be desynchronized")
    }

    func testAllBundledSpriteAndClipFilesExistInRepository() {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let spritesDir = packageRoot.appendingPathComponent("Sources/BlemmiApp/Resources/Sprites")
        let clipsDir = spritesDir.appendingPathComponent("Clips")

        for character in CharacterID.allCases {
            let fileURL = spritesDir.appendingPathComponent("\(character.spriteName).png")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: fileURL.path),
                "Missing bundled sprite PNG: \(fileURL.path)"
            )
        }

        for clip in AnimationClipID.allCases {
            let clipURL = clipsDir.appendingPathComponent("\(clip.rawValue).png")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: clipURL.path),
                "Missing bundled cel clip strip PNG: \(clipURL.path)"
            )
            XCTAssertGreaterThanOrEqual(clip.frameCount, 3)
            XCTAssertGreaterThanOrEqual(clip.fps, 8.0)
            XCTAssertLessThanOrEqual(clip.fps, 16.0)
        }
    }
}
