import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testChillIdleFramesAnimateAndRotateDuringCalmFocus() {
        var engine = EscalationEngine()
        var seenSprites = Set<CharacterID>()

        for _ in 0..<50 {
            engine.tick(evaluation: .allowed)
            for _ in 0..<4 {
                engine.stepAnimation(dt: 0.25)
                seenSprites.insert(engine.cornerCharacter)
            }
        }

        XCTAssertEqual(engine.tier, .calm)
        XCTAssertTrue(seenSprites.contains(.blemmiWorking))
        XCTAssertTrue(seenSprites.contains(.blemmiWorkingFlip))
        XCTAssertTrue(seenSprites.contains(.blemmiTwirling))
        XCTAssertTrue(seenSprites.contains(.blemmiClubSwing))
        XCTAssertTrue(seenSprites.contains(.blemmiCup))
        XCTAssertTrue(seenSprites.contains(.blemmiCupSip))
    }

    func testAllFourScenariosProduceExpectedChoreographedActors() {
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

        // 1. Pyramid builds 6 stacked Blemmis + Angel onlooker
        var pyr = EscalationEngine()
        pyr.preferredScenario = .pyramid
        for _ in 0..<12 {
            pyr.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<4 { pyr.stepAnimation(dt: 0.25) }
        }
        XCTAssertGreaterThanOrEqual(pyr.stageActors.count, 6)
        XCTAssertTrue(pyr.stageActors.contains { $0.sprite == .blemmiBrace })

        // 2. Bud & Catch throws baby, grows, buds, and plays catch
        var catchEngine = EscalationEngine()
        catchEngine.preferredScenario = .budAndCatch
        var sawBud = false
        var sawThrow = false
        var sawBaby = false
        for _ in 0..<14 {
            catchEngine.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<4 {
                catchEngine.stepAnimation(dt: 0.25)
                if catchEngine.stageActors.contains(where: { $0.sprite == .blemmiBud1 || $0.sprite == .blemmiBud2 }) { sawBud = true }
                if catchEngine.stageActors.contains(where: { $0.sprite == .blemmiThrow }) { sawThrow = true }
                if catchEngine.stageActors.contains(where: { $0.sprite == .blemmiBaby }) { sawBaby = true }
            }
        }
        XCTAssertTrue(sawBud)
        XCTAssertTrue(sawThrow)
        XCTAssertTrue(sawBaby)

        // 3. Bud & Swallow grows giant in the middle of the window
        var swallow = EscalationEngine()
        swallow.preferredScenario = .budAndSwallow
        var maxScale = 0.0
        var sawGulp = false
        for _ in 0..<16 {
            swallow.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<4 {
                swallow.stepAnimation(dt: 0.25)
                for actor in swallow.stageActors {
                    maxScale = max(maxScale, actor.scale)
                    if actor.sprite == .blemmiGulp1 || actor.sprite == .blemmiGulp2 {
                        sawGulp = true
                    }
                }
            }
        }
        XCTAssertTrue(sawGulp)
        XCTAssertGreaterThan(maxScale, 1.5, "Swallowing baby Blemmis should grow the center Blemmi large")

        // 4. Angel Drop descends from top and places Blemmis along bottom
        var angel = EscalationEngine()
        angel.preferredScenario = .angelDrop
        var sawAngel = false
        var sawBottomBlemmi = false
        for _ in 0..<10 {
            angel.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<4 {
                angel.stepAnimation(dt: 0.25)
                if angel.stageActors.contains(where: { $0.sprite == .angelCarry1 || $0.sprite == .angelCarry2 }) {
                    sawAngel = true
                }
                if angel.stageActors.contains(where: { $0.sprite.kind == .blemmye && $0.y >= 0.80 }) {
                    sawBottomBlemmi = true
                }
            }
        }
        XCTAssertTrue(sawAngel)
        XCTAssertTrue(sawBottomBlemmi)
    }

    func testAllThreeExitChoreographiesPlayAndClearCleanly() {
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        for exitMode in ExitChoreography.allCases {
            var engine = EscalationEngine()
            engine.preferredScenario = .pyramid
            engine.preferredExit = exitMode

            for _ in 0..<8 {
                engine.tick(evaluation: .distracted(reason: reason))
                for _ in 0..<4 { engine.stepAnimation(dt: 0.25) }
            }
            XCTAssertFalse(engine.stageActors.isEmpty)

            // Return to task -> begins chosen exit choreography
            engine.tick(evaluation: .allowed)
            XCTAssertEqual(engine.activeExit, exitMode)
            XCTAssertTrue(engine.isExiting)

            var sawExpectedExitSprite = false
            for _ in 0..<14 {
                engine.stepAnimation(dt: 0.25)
                switch exitMode {
                case .cartwheelOff:
                    if engine.stageActors.contains(where: { $0.sprite == .blemmiCartwheel1 || $0.sprite == .blemmiCartwheel2 }) {
                        sawExpectedExitSprite = true
                    }
                case .angelCarryOff:
                    if engine.stageActors.contains(where: { $0.sprite == .angelCarry1 || $0.sprite == .angelCarry2 }) {
                        sawExpectedExitSprite = true
                    }
                case .swallowChain:
                    if engine.stageActors.contains(where: { $0.sprite == .blemmiGulp1 || $0.sprite == .blemmiGulp2 }) {
                        sawExpectedExitSprite = true
                    }
                }
            }

            XCTAssertTrue(sawExpectedExitSprite, "Exit \(exitMode) did not display its expected animation frames")
            XCTAssertFalse(engine.isExiting, "Exit \(exitMode) should finish after exitDurationSeconds")
            XCTAssertTrue(engine.stageActors.isEmpty, "Stage actors should clear after \(exitMode)")
        }
    }

    func testPokeAddsExtraBlemmiUpToCap() {
        var engine = EscalationEngine()
        engine.tick(evaluation: .distracted(reason: .disallowedApp(appName: "Slack")))

        var added = 0
        for _ in 0..<12 {
            if engine.pokeFigure() != nil {
                added += 1
            }
        }
        XCTAssertEqual(added, EscalationEngine.maxPokeActors)
    }
}
