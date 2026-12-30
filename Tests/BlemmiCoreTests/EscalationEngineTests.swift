import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testSlowCoreActivityLoopsAndSwitchesAroundTenMinutesWithIntermediateFrames() {
        var engine = EscalationEngine(seed: 42)
        let initialActivity = engine.currentSeatedActivity
        var seenInitialFrames = Set<CharacterID>()

        // Advance 10 seconds -> stays in the same slow core activity, cycling its multi-frame loop
        for _ in 0..<160 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            seenInitialFrames.insert(engine.cornerCharacter)
        }
        XCTAssertEqual(engine.currentSeatedActivity, initialActivity)
        XCTAssertGreaterThanOrEqual(seenInitialFrames.count, 3)

        // Advance through the ~10 minute mark (up to 730s) -> must transition via seated_rest & reach frames!
        var sawSeatedRest = false
        var sawReachTransition = false
        for _ in 0..<730 {
            engine.stepAnimation(dt: 1.0)
            if engine.cornerCharacter == .blemmiSeatedRest { sawSeatedRest = true }
            if engine.cornerCharacter == .blemmiReachScroll
                || engine.cornerCharacter == .blemmiReachClub
                || engine.cornerCharacter == .blemmiReachCup {
                sawReachTransition = true
            }
            // Step finely once transition starts so we observe all intermediate frames
            if engine.nextSeatedActivity != nil {
                for _ in 0..<32 {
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

        XCTAssertNotEqual(engine.currentSeatedActivity, initialActivity, "Should switch core activity around ~10 minutes")
        XCTAssertTrue(sawSeatedRest, "Activity switch should pause in neutral seated_rest")
        XCTAssertTrue(sawReachTransition, "Activity switch should pass through reach prop frames")
    }

    func testAllThreeBlockingTacticsProduceExpectedActorsAndCandles() {
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

        // 1. Candlelight Reading dims deeper, conjures flickering candles with glow, and reads by them
        var candles = EscalationEngine(seed: 7)
        candles.preferredScenario = .candlelight
        var sawConjure = false
        var maxCandles = 0
        for _ in 0..<14 {
            candles.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<16 {
                candles.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                if candles.stageActors.contains(where: { $0.sprite == .blemmiConjure1 || $0.sprite == .blemmiConjure2 }) {
                    sawConjure = true
                }
                let count = candles.stageActors.filter { $0.sprite.kind == .candle && $0.hasCandleGlow }.count
                maxCandles = max(maxCandles, count)
            }
        }
        XCTAssertTrue(sawConjure)
        XCTAssertGreaterThanOrEqual(maxCandles, 4)
        XCTAssertGreaterThan(candles.effectiveDimOpacity, 0.55)

        // 2. Tightly stacked pyramid with exact point-space offsets
        var pyr = EscalationEngine(seed: 8)
        pyr.preferredScenario = .pyramid
        for _ in 0..<12 {
            pyr.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<16 { pyr.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        let baseActors = pyr.stageActors.filter { $0.id.hasPrefix("pyr-b") }
        let midActors = pyr.stageActors.filter { $0.id.hasPrefix("pyr-m") }
        let topActor = pyr.stageActors.first { $0.id == "pyr-top" }
        XCTAssertEqual(baseActors.count, 3)
        XCTAssertEqual(midActors.count, 2)
        XCTAssertNotNil(topActor)
        XCTAssertLessThan(abs(midActors[0].offsetY - baseActors[0].offsetY), EscalationEngine.baseSpritePoints)
        XCTAssertEqual(topActor?.offsetY ?? 0, midActors[0].offsetY * 2, accuracy: 1.0)

        // 3. Angel Drop uses tight shoulder contact and places Blemmis along bottom
        var angel = EscalationEngine(seed: 9)
        angel.preferredScenario = .angelDrop
        var sawTightGrip = false
        var sawBottomBlemmi = false
        for _ in 0..<11 {
            angel.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<16 {
                angel.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                if angel.stageActors.contains(where: { $0.sprite.kind == .angel && $0.offsetY < -40 && $0.offsetY > -90 }) {
                    sawTightGrip = true
                }
                if angel.stageActors.contains(where: { $0.sprite.kind == .blemmye && $0.y >= 0.80 }) {
                    sawBottomBlemmi = true
                }
            }
        }
        XCTAssertTrue(sawTightGrip)
        XCTAssertTrue(sawBottomBlemmi)
    }

    func testExitsRandomlySwitchBetweenAngelCarryAndCartwheelOnly() {
        XCTAssertEqual(ExitChoreography.allCases, [.cartwheelOff, .angelCarryOff])
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        for exitMode in ExitChoreography.allCases {
            var engine = EscalationEngine(seed: 99)
            engine.preferredScenario = .candlelight
            engine.preferredExit = exitMode

            for _ in 0..<9 {
                engine.tick(evaluation: .distracted(reason: reason))
                for _ in 0..<16 { engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
            }
            XCTAssertFalse(engine.stageActors.isEmpty)

            engine.tick(evaluation: .allowed)
            XCTAssertEqual(engine.activeExit, exitMode)
            XCTAssertTrue(engine.isExiting)

            var sawExpected = false
            for _ in 0..<50 {
                engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                switch exitMode {
                case .cartwheelOff:
                    if engine.stageActors.contains(where: { ($0.sprite == .blemmiCartwheel1 || $0.sprite == .blemmiCartwheel2) && $0.isSnappyStopMotion }) {
                        sawExpected = true
                    }
                case .angelCarryOff:
                    if engine.stageActors.contains(where: { ($0.sprite == .angelCarry1 || $0.sprite == .angelCarry2) && !$0.isSnappyStopMotion }) {
                        sawExpected = true
                    }
                }
            }

            XCTAssertTrue(sawExpected, "Exit \(exitMode) failed expected frame/cadence check")
            XCTAssertFalse(engine.isExiting)
            XCTAssertTrue(engine.stageActors.isEmpty)
        }
    }

    func testPokeAddsExtraBlemmiUpToCap() {
        var engine = EscalationEngine(seed: 12)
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
