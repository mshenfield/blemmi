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

    func testBlockingTacticsUseCornerLaunchedCandlelightAndGrowingStackWithoutMarching() {
        XCTAssertEqual(BlockingScenario.allCases, [.candlelight, .pyramid])
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

        // 1. Candlelight: NO extra Blemmi on screen; corner Blemmi stays sitting & reading
        //    while launching candle flames in quick succession from its corner position!
        var candles = EscalationEngine(seed: 7)
        candles.preferredScenario = .candlelight
        candles.cornerOriginX = 0.88
        candles.cornerOriginY = 0.82
        var sawFlameOrb = false
        var sawSettledCandle = false
        var maxCandles = 0
        for _ in 0..<14 {
            candles.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 {
                candles.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                if candles.stageActors.contains(where: { $0.orbPhase > 0.5 && $0.hasCandleGlow }) {
                    sawFlameOrb = true
                }
                if candles.stageActors.contains(where: { $0.sprite.kind == .candle && $0.orbPhase == 0.0 }) {
                    sawSettledCandle = true
                }
                // Never spawns an extra Blemmi on screen during Candlelight
                XCTAssertTrue(candles.stageActors.allSatisfy { $0.sprite.kind == .candle })
                maxCandles = max(maxCandles, candles.stageActors.count)
            }
        }
        XCTAssertTrue(sawFlameOrb, "Should float glowing candle flames out from corner Blemmi")
        XCTAssertTrue(sawSettledCandle, "Flames should expand into flickering candles")
        XCTAssertGreaterThanOrEqual(maxCandles, 20, "Rapid flames should cover the screen with candles")
        XCTAssertEqual(candles.cornerStandProgress, 0.0, accuracy: 0.01, "Corner Blemmi should remain seated during Candlelight")
        XCTAssertTrue(
            [.blemmiRead1, .blemmiRead2, .blemmiRead3, .blemmiRead4, .blemmiRead5].contains(candles.cornerCharacter),
            "Corner Blemmi should keep reading while sending out candle flames"
        )

        // 2. Growing Stack keeps expanding past 6 Blemmis into large screen-covering shapes
        var stack = EscalationEngine(seed: 8)
        stack.preferredScenario = .pyramid
        for _ in 0..<26 {
            stack.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { stack.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        XCTAssertGreaterThanOrEqual(stack.stageActors.count, 18, "Stack should keep expanding beyond initial 6-Blemmi pyramid")
    }

    func testConfigurableScenariosAndExitsAreRespected() {
        let reason = DistractionReason.disallowedSite(appName: "Chrome", domain: "reddit.com")

        // Restrict to only Growing Stack and only Angel Carry
        var engine = EscalationEngine(seed: 21)
        engine.enabledScenarios = [.pyramid]
        engine.enabledExits = [.angelCarryOff]

        for _ in 0..<8 {
            engine.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        XCTAssertEqual(engine.activeScenario, .pyramid)
        XCTAssertFalse(engine.stageActors.isEmpty)

        engine.tick(evaluation: .allowed)
        XCTAssertEqual(engine.activeExit, .angelCarryOff)

        // Disabling all scenarios and exits cleanly disables stage animations
        var quiet = EscalationEngine(seed: 22)
        quiet.enabledScenarios = []
        quiet.enabledExits = []
        for _ in 0..<6 {
            quiet.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { quiet.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        XCTAssertNil(quiet.activeScenario)
        XCTAssertTrue(quiet.stageActors.isEmpty)
    }

    func testExitsUseSmoothProportionLockedCartwheelAndAngelCarryOnly() {
        XCTAssertEqual(ExitChoreography.allCases, [.cartwheelOff, .angelCarryOff])
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        for exitMode in ExitChoreography.allCases {
            var engine = EscalationEngine(seed: 99)
            engine.preferredScenario = .pyramid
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

    func testPokeBoundsExtraBlemmiFromScreenEdge() {
        var engine = EscalationEngine(seed: 12)
        engine.tick(evaluation: .distracted(reason: .disallowedApp(appName: "Slack")))

        let spawned = engine.pokeFigure()
        XCTAssertNotNil(spawned)
        if let actor = spawned {
            XCTAssertTrue(actor.x < 0.0 || actor.x > 1.0, "Poked Blemmi should enter from off-screen edge")
        }
    }
}
