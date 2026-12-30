import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testSlowCoreActivityLoopsAndSwitchesAroundSevenMinutesWithIntermediateFrames() {
        var engine = EscalationEngine(seed: 42)
        let initialActivity = engine.currentSeatedActivity
        var seenInitialFrames = Set<CharacterID>()

        for _ in 0..<240 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            seenInitialFrames.insert(engine.cornerCharacter)
        }
        XCTAssertEqual(engine.currentSeatedActivity, initialActivity)
        XCTAssertTrue(seenInitialFrames.contains(.blemmiRead5) || seenInitialFrames.count >= 3)

        var sawSeatedRest = false
        var sawReachTransition = false
        for _ in 0..<500 {
            engine.stepAnimation(dt: 1.0)
            if engine.cornerCharacter == .blemmiSeatedRest { sawSeatedRest = true }
            if engine.cornerCharacter == .blemmiReachScroll
                || engine.cornerCharacter == .blemmiReachClub
                || engine.cornerCharacter == .blemmiReachCup {
                sawReachTransition = true
            }
            if engine.nextSeatedActivity != nil {
                for _ in 0..<60 {
                    engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                    if engine.cornerCharacter == .blemmiSeatedRest { sawSeatedRest = true }
                    if engine.cornerCharacter == .blemmiReachScroll
                        || engine.cornerCharacter == .blemmiReachClub
                        || engine.cornerCharacter == .blemmiReachCup {
                        sawReachTransition = true
                    }
                }
                break
            }
        }

        XCTAssertNotEqual(engine.currentSeatedActivity, initialActivity, "Should switch core activity around ~7 minutes")
        XCTAssertTrue(sawSeatedRest)
        XCTAssertTrue(sawReachTransition)
    }

    func testCornerBlemmiStandsUpAndGrowsBiggerWhenWarning() {
        var engine = EscalationEngine(seed: 5)
        let seatedScale = engine.cornerScale
        XCTAssertEqual(engine.cornerStandProgress, 0.0, accuracy: 0.001)

        engine.tick(evaluation: .distracted(reason: .disallowedApp(appName: "Discord")))
        for _ in 0..<24 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
        }

        XCTAssertEqual(engine.cornerStandProgress, 1.0, accuracy: 0.01)
        XCTAssertGreaterThan(engine.cornerScale, seatedScale + 0.2, "Standing Blemmi should grow visibly bigger when uncrouched")
    }

    func testAllThreeBlockingTacticsUseStatefulEntriesPalmOrbsGrowingStacksAndMarching() {
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

        // 1. Candlelight: Blemmi enters physically, lights palm-orb candles that expand into candles, then stands taller
        var candles = EscalationEngine(seed: 7)
        candles.preferredScenario = .candlelight
        var sawOrb = false
        var sawSettledCandle = false
        var sawStandTaller = false
        for _ in 0..<14 {
            candles.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 {
                candles.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                if candles.stageActors.contains(where: { $0.orbPhase > 0.5 && $0.hasCandleGlow }) {
                    sawOrb = true
                }
                if candles.stageActors.contains(where: { $0.sprite.kind == .candle && $0.orbPhase == 0.0 }) {
                    sawSettledCandle = true
                }
                if candles.stageActors.contains(where: { $0.id == "candle-reader" && $0.scale > 1.10 }) {
                    sawStandTaller = true
                }
            }
        }
        XCTAssertTrue(sawOrb, "Should float glowing orb from palm")
        XCTAssertTrue(sawSettledCandle, "Orb should expand into a flickering candle")
        XCTAssertTrue(sawStandTaller, "Candlelight Blemmi should stand up taller after lighting initial candle")

        // 2. Growing Stack keeps expanding past 6 Blemmis into large screen-covering shapes
        var stack = EscalationEngine(seed: 8)
        stack.preferredScenario = .pyramid
        for _ in 0..<26 {
            stack.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { stack.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        XCTAssertGreaterThanOrEqual(stack.stageActors.count, 18, "Stack should keep expanding beyond initial 6-Blemmi pyramid")

        // 3. Blemmi March: Angels lower Blemmis who then march smoothly along the bottom
        var march = EscalationEngine(seed: 9)
        march.preferredScenario = .angelDrop
        var xsForFirstBlemmi: [Double] = []
        for _ in 0..<10 {
            march.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 {
                march.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                if let b = march.stageActors.first(where: { $0.id == "am-blemmi-0" && $0.y >= 0.84 }) {
                    xsForFirstBlemmi.append(b.x)
                }
            }
        }
        XCTAssertGreaterThan(Set(xsForFirstBlemmi.map { Int($0 * 100) }).count, 4, "Delivered Blemmi should march across the bottom")
    }

    func testExitsUseSmoothProportionLockedCartwheelAndAngelCarryOnly() {
        XCTAssertEqual(ExitChoreography.allCases, [.cartwheelOff, .angelCarryOff])
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        for exitMode in ExitChoreography.allCases {
            var engine = EscalationEngine(seed: 99)
            engine.preferredScenario = .candlelight
            engine.preferredExit = exitMode

            for _ in 0..<9 {
                engine.tick(evaluation: .distracted(reason: reason))
                for _ in 0..<30 { engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
            }
            XCTAssertFalse(engine.stageActors.isEmpty)

            engine.tick(evaluation: .allowed)
            XCTAssertEqual(engine.activeExit, exitMode)
            XCTAssertTrue(engine.isExiting)

            var sawContinuousRotation = false
            var sawAngel = false
            for _ in 0..<90 {
                engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                switch exitMode {
                case .cartwheelOff:
                    if engine.stageActors.contains(where: { $0.sprite == .blemmiCartwheel1 && abs($0.rotationDegrees) > 60 && $0.scaleX == 1.0 && $0.scaleY == 1.0 }) {
                        sawContinuousRotation = true
                    }
                case .angelCarryOff:
                    if engine.stageActors.contains(where: { $0.sprite == .angelCarry1 || $0.sprite == .angelCarry2 }) {
                        sawAngel = true
                    }
                }
            }

            if exitMode == .cartwheelOff {
                XCTAssertTrue(sawContinuousRotation, "Cartwheel should smoothly rotate continuously with preserved proportion")
            } else {
                XCTAssertTrue(sawAngel)
            }
            XCTAssertFalse(engine.isExiting)
            XCTAssertTrue(engine.stageActors.isEmpty)
        }
    }

    func testPokeMarchesExtraBlemmiFromScreenEdge() {
        var engine = EscalationEngine(seed: 12)
        engine.tick(evaluation: .distracted(reason: .disallowedApp(appName: "Slack")))

        let spawned = engine.pokeFigure()
        XCTAssertNotNil(spawned)
        // Should start off-screen (x < 0 or x > 1) rather than popping into mid-screen!
        if let actor = spawned {
            XCTAssertTrue(actor.x < 0.0 || actor.x > 1.0, "Poked Blemmi should march in from off-screen edge")
        }
    }
}
