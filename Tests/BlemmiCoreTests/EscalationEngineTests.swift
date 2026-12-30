import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testFullEscalationProgressionAndInstantRecovery() {
        var engine = EscalationEngine()
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "reddit.com")

        XCTAssertEqual(engine.tier, .calm)
        XCTAssertEqual(engine.cornerCharacter, .blemmiCalm)
        XCTAssertTrue(engine.spawnedFigures.isEmpty)

        // 1s -> warning
        let cue1 = engine.tick(evaluation: .distracted(reason: reason))
        XCTAssertTrue(cue1)
        XCTAssertEqual(engine.tier, .warning)
        XCTAssertEqual(engine.cornerCharacter, .blemmiAnnoyed)
        XCTAssertNotNil(engine.cornerMessage)
        XCTAssertEqual(engine.totalDistractionEpisodes, 1)

        // Advance to 5s -> admonition (first figure is a nun!)
        for _ in 2...5 {
            engine.tick(evaluation: .distracted(reason: reason))
        }
        XCTAssertEqual(engine.tier, .admonition)
        XCTAssertEqual(engine.spawnedFigures.count, 1)
        XCTAssertEqual(engine.spawnedFigures[0].character.kind, .nun)
        XCTAssertEqual(engine.totalDistractionEpisodes, 1)

        // Advance to 12s -> multiplying (furious Blemmi + multiple figures including church weirdo)
        for _ in 6...12 {
            engine.tick(evaluation: .distracted(reason: reason))
        }
        XCTAssertEqual(engine.tier, .multiplying)
        XCTAssertEqual(engine.cornerCharacter, .blemmiAngry)
        XCTAssertGreaterThanOrEqual(engine.spawnedFigures.count, 3)
        XCTAssertEqual(engine.spawnedFigures[1].character.kind, .churchWeirdo)

        // Advance to 25s -> siege
        for _ in 13...25 {
            engine.tick(evaluation: .distracted(reason: reason))
        }
        XCTAssertEqual(engine.tier, .siege)
        XCTAssertGreaterThanOrEqual(engine.spawnedFigures.count, 7)

        // Return to allowed app -> instant swarm dismissal & recovery message
        let recoveryCue = engine.tick(evaluation: .allowed)
        XCTAssertFalse(recoveryCue)
        XCTAssertEqual(engine.tier, .calm)
        XCTAssertEqual(engine.cornerCharacter, .blemmiCalm)
        XCTAssertTrue(engine.spawnedFigures.isEmpty)
        XCTAssertNotNil(engine.cornerMessage)

        // Recovery message clears after 3 calm ticks
        engine.tick(evaluation: .allowed)
        engine.tick(evaluation: .allowed)
        engine.tick(evaluation: .allowed)
        XCTAssertNil(engine.cornerMessage)
    }

    func testPokeMultipliesUpToMaximumCap() {
        var engine = EscalationEngine()
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        // Poking while calm does nothing
        XCTAssertNil(engine.pokeFigure())

        engine.tick(evaluation: .distracted(reason: reason))
        let spawned = engine.pokeFigure()
        XCTAssertNotNil(spawned)
        XCTAssertEqual(engine.spawnedFigures.count, 1)
        XCTAssertEqual(engine.cornerCharacter, .blemmiAngry)

        // Repeatedly poking caps safely at maxSwarmFigures
        for _ in 0..<30 {
            _ = engine.pokeFigure()
        }
        XCTAssertEqual(engine.spawnedFigures.count, EscalationEngine.maxSwarmFigures)
        XCTAssertNil(engine.pokeFigure())
    }
}
