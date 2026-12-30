import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testFullEscalationProgressionAndInstantRecovery() {
        var engine = EscalationEngine()
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "reddit.com")

        XCTAssertEqual(engine.tier, .calm)
        XCTAssertEqual(engine.cornerCharacter, .blemmiWorking)
        XCTAssertTrue(engine.spawnedFigures.isEmpty)

        // 1s -> warning (Blemmi watching with club & buckler)
        let cue1 = engine.tick(evaluation: .distracted(reason: reason))
        XCTAssertTrue(cue1)
        XCTAssertEqual(engine.tier, .warning)
        XCTAssertEqual(engine.cornerCharacter, .blemmiWatching)
        XCTAssertNotNil(engine.cornerMessage)
        XCTAssertEqual(engine.totalDistractionEpisodes, 1)

        // Advance to 5s -> admonition (candle-snuffer Blemmi + pointing Blemmi)
        for _ in 2...5 {
            engine.tick(evaluation: .distracted(reason: reason))
        }
        XCTAssertEqual(engine.tier, .admonition)
        XCTAssertEqual(engine.cornerCharacter, .blemmiTorch)
        XCTAssertEqual(engine.spawnedFigures.count, 1)
        XCTAssertEqual(engine.spawnedFigures[0].character, .blemmiPointing)
        XCTAssertEqual(engine.totalDistractionEpisodes, 1)

        // Advance to 12s -> multiplying (charging Blemmi + Cathedral Gargoyle + more Blemmyes)
        for _ in 6...12 {
            engine.tick(evaluation: .distracted(reason: reason))
        }
        XCTAssertEqual(engine.tier, .multiplying)
        XCTAssertEqual(engine.cornerCharacter, .blemmiCharging)
        XCTAssertGreaterThanOrEqual(engine.spawnedFigures.count, 3)
        XCTAssertEqual(engine.spawnedFigures[1].character, .gargoyle)

        // Advance to 25s -> siege
        for _ in 13...25 {
            engine.tick(evaluation: .distracted(reason: reason))
        }
        XCTAssertEqual(engine.tier, .siege)
        XCTAssertGreaterThanOrEqual(engine.spawnedFigures.count, 7)

        // Return to allowed app -> instant swarm dismissal & approving blemmiDone
        let recoveryCue = engine.tick(evaluation: .allowed)
        XCTAssertFalse(recoveryCue)
        XCTAssertEqual(engine.tier, .calm)
        XCTAssertEqual(engine.cornerCharacter, .blemmiDone)
        XCTAssertTrue(engine.spawnedFigures.isEmpty)
        XCTAssertNotNil(engine.cornerMessage)

        // Recovery clears after 3 calm ticks back to blemmiWorking
        engine.tick(evaluation: .allowed)
        engine.tick(evaluation: .allowed)
        engine.tick(evaluation: .allowed)
        XCTAssertEqual(engine.cornerCharacter, .blemmiWorking)
        XCTAssertNil(engine.cornerMessage)
    }

    func testPokeMultipliesBlemmyesUpToMaximumCap() {
        var engine = EscalationEngine()
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        XCTAssertNil(engine.pokeFigure())

        engine.tick(evaluation: .distracted(reason: reason))
        let spawned = engine.pokeFigure()
        XCTAssertNotNil(spawned)
        XCTAssertEqual(spawned?.character.kind, .blemmye)
        XCTAssertEqual(engine.spawnedFigures.count, 1)
        XCTAssertEqual(engine.cornerCharacter, .blemmiCharging)

        for _ in 0..<30 {
            _ = engine.pokeFigure()
        }
        XCTAssertEqual(engine.spawnedFigures.count, EscalationEngine.maxSwarmFigures)
        XCTAssertNil(engine.pokeFigure())
    }

    func testChillIdlePosesRotateDuringCalmFocus() {
        var engine = EscalationEngine()
        XCTAssertEqual(engine.cornerCharacter, .blemmiWorking)

        // Advance through 1st rotation window -> spinning club
        for _ in 0..<EscalationEngine.chillPoseRotationSeconds {
            engine.tick(evaluation: .allowed)
        }
        XCTAssertEqual(engine.cornerCharacter, .blemmiTwirling)

        // Advance through 2nd rotation window -> sipping cup
        for _ in 0..<EscalationEngine.chillPoseRotationSeconds {
            engine.tick(evaluation: .allowed)
        }
        XCTAssertEqual(engine.cornerCharacter, .blemmiCup)

        // Advance through 3rd rotation window -> cycles back to writing
        for _ in 0..<EscalationEngine.chillPoseRotationSeconds {
            engine.tick(evaluation: .allowed)
        }
        XCTAssertEqual(engine.cornerCharacter, .blemmiWorking)
    }
}
