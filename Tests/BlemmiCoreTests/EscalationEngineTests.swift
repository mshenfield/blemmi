import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testHubPoseGraphTraversesSeatedRestAndPlays12To16FpsLoopsAndSwitchesAroundSevenMinutes() {
        var engine = EscalationEngine(seed: 42)
        let initialActivity = engine.currentSeatedActivity
        var seenFrameIndices = Set<Int>()

        for _ in 0..<180 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if let frame = engine.cornerClipFrame {
                seenFrameIndices.insert(frame.frameIndex)
            }
        }
        XCTAssertEqual(engine.currentSeatedActivity, initialActivity)
        XCTAssertGreaterThan(seenFrameIndices.count, 10, "12-16fps loop should advance smoothly through many frames")

        // Advance until ~7 minute switch and verify graph bridges cleanly through .seatedRest
        var sawBridge = false
        for _ in 0..<500 {
            engine.stepAnimation(dt: 1.0)
            if engine.currentSeatedActivity != initialActivity {
                for _ in 0..<90 {
                    engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                    if let seg = engine.poseGraph.activeSegment,
                       seg.clip == .bridgeRestToRead || seg.clip == .bridgeRestToClub || seg.clip == .bridgeRestToCup {
                        sawBridge = true
                    }
                }
                break
            }
        }

        XCTAssertNotEqual(engine.currentSeatedActivity, initialActivity, "Should switch core activity around ~7 minutes")
        XCTAssertTrue(sawBridge, "Activity switch should traverse bridge clips through .seatedRest hub")
    }

    func testClickReactionsRouteThroughPoseGraphAndReturnSeamlessly() {
        var engine = EscalationEngine(seed: 11)
        XCTAssertEqual(engine.poseGraph.currentNode, .reading)

        // 1. Clicking while calm & reading triggers lookUpConcerned through .seatedRest and returns to .reading
        let reaction = engine.handleCornerClick()
        XCTAssertEqual(reaction, .lookUpConcerned)
        var sawConcernedClip = false
        for _ in 0..<140 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if engine.cornerClipFrame?.clip == .reactConcerned {
                sawConcernedClip = true
            }
        }
        XCTAssertTrue(sawConcernedClip, "Should play 16fps concerned-look reaction clip")
        XCTAssertEqual(engine.poseGraph.currentNode, .reading, "Should seamlessly return to reading hub after reaction")
        XCTAssertNil(engine.poseGraph.activeReaction)

        // 2. Explicit shakeClub reaction bridges through .seatedRest -> .clubSwing -> shake -> back to .reading
        engine.triggerClickReaction(.shakeClub)
        var sawShakeClip = false
        for _ in 0..<180 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if engine.cornerClipFrame?.clip == .reactShakeClub {
                sawShakeClip = true
            }
        }
        XCTAssertTrue(sawShakeClip)
        XCTAssertEqual(engine.poseGraph.currentNode, .reading)

        // 3. Clicking during Candlelight plays snuffCandle reaction and snuffs a lit candle!
        var candleEngine = EscalationEngine(seed: 13)
        candleEngine.preferredScenario = .candlelight
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "youtube.com")
        for _ in 0..<7 {
            candleEngine.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { candleEngine.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        let countBefore = candleEngine.stageActors.count
        XCTAssertGreaterThan(countBefore, 3)

        let snuffReaction = candleEngine.handleCornerClick()
        XCTAssertEqual(snuffReaction, .snuffCandle)
        XCTAssertEqual(candleEngine.snuffedCandleCount, 1)
        XCTAssertLessThan(candleEngine.stageActors.count, countBefore)

        var sawSnuffClip = false
        for _ in 0..<150 {
            candleEngine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if candleEngine.cornerClipFrame?.clip == .reactSnuffCandle {
                sawSnuffClip = true
            }
        }
        XCTAssertTrue(sawSnuffClip, "Should play 16fps candle-snuff reaction clip")
    }

    func testCornerBlemmiStandsUpAndGrowsBiggerWhenWarning() {
        var engine = EscalationEngine(seed: 5)
        let seatedScale = engine.cornerScale
        XCTAssertEqual(engine.cornerStandProgress, 0.0, accuracy: 0.001)

        engine.tick(evaluation: .distracted(reason: .disallowedApp(appName: "Discord")))
        for _ in 0..<60 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
        }

        XCTAssertEqual(engine.poseGraph.currentNode, .standingIdle)
        XCTAssertEqual(engine.cornerStandProgress, 1.0, accuracy: 0.01)
        XCTAssertGreaterThan(engine.cornerScale, seatedScale + 0.2, "Standing Blemmi should grow visibly bigger when uncrouched")
    }

    func testAllFourBlockingTacticsWorkSeamlessly() {
        XCTAssertEqual(BlockingScenario.allCases, [.candlelight, .borderCreep, .cursorCreep, .pyramid])
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

        // 1. Candlelight: NO extra Blemmi on screen; corner Blemmi stays seated & reading launching rapid flames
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
                XCTAssertTrue(candles.stageActors.allSatisfy { $0.sprite.kind == .candle })
                maxCandles = max(maxCandles, candles.stageActors.count)
            }
        }
        XCTAssertTrue(sawFlameOrb)
        XCTAssertTrue(sawSettledCandle)
        XCTAssertGreaterThanOrEqual(maxCandles, 20)
        XCTAssertEqual(candles.cornerStandProgress, 0.0, accuracy: 0.01)

        // 2. Border Creep: illuminated vines scale smoothly 0 -> 1 and retract cleanly when returning to work
        var border = EscalationEngine(seed: 14)
        border.preferredScenario = .borderCreep
        for _ in 0..<12 {
            border.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { border.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        XCTAssertGreaterThan(border.borderCreepProgress, 0.5, "Border vines should creep significantly inward")
        XCTAssertTrue(border.hasStageVisuals)
        XCTAssertEqual(border.cornerStandProgress, 0.0, accuracy: 0.01, "Corner Blemmi stays calmly seated during Border Creep")

        border.tick(evaluation: .allowed)
        for _ in 0..<70 { border.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        XCTAssertEqual(border.borderCreepProgress, 0.0, accuracy: 0.001, "Border vines should retract completely when calm")

        // 3. Cursor Creep: sneaky shield-peeking Blemmi enters from edge and tracks moving cursor + click reaction
        var cursor = EscalationEngine(seed: 15)
        cursor.preferredScenario = .cursorCreep
        cursor.cursorX = 0.30
        cursor.cursorY = 0.35
        for _ in 0..<6 {
            cursor.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { cursor.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        guard let initialCreeper = cursor.stageActors.first(where: { $0.id == "cursor-creeper-0" }) else {
            return XCTFail("Expected cursor creeper actor")
        }
        let xAtLeft = initialCreeper.x

        // Move cursor across the screen and verify creeper stalks it
        cursor.cursorX = 0.80
        cursor.cursorY = 0.65
        for _ in 0..<60 { cursor.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        guard let movedCreeper = cursor.stageActors.first(where: { $0.id == "cursor-creeper-0" }) else {
            return XCTFail("Expected cursor creeper after cursor move")
        }
        XCTAssertGreaterThan(movedCreeper.x, xAtLeft + 0.25, "Cursor creeper should follow moving cursor")

        cursor.notifyCursorClick()
        XCTAssertEqual(cursor.stageActors.first(where: { $0.id == "cursor-creeper-0" })?.caption, "bonk?")
        XCTAssertEqual(cursor.poseGraph.activeReaction, .shakeClub)

        // 4. Growing Stack keeps expanding past 6 Blemmis into large screen-covering shapes
        var stack = EscalationEngine(seed: 8)
        stack.preferredScenario = .pyramid
        for _ in 0..<26 {
            stack.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { stack.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        XCTAssertGreaterThanOrEqual(stack.stageActors.count, 18)
    }

    func testConfigurableScenariosAndExitsAreRespected() {
        let reason = DistractionReason.disallowedSite(appName: "Chrome", domain: "reddit.com")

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
                XCTAssertTrue(sawContinuousRotation)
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
