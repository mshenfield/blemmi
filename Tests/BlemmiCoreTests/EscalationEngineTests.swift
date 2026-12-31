import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testHubPoseGraphTraversesSeatedRestAndPlaysCelLoopsAndSwitchesAroundSevenMinutes() {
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
        XCTAssertEqual(seenFrameIndices.count, AnimationClipID.loopReading.frameCount, "Reading cel loop should step cleanly through all 8 drawn cels")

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

    func testClubSwingRandomlyMixesAllFourHandDrawnSubAnimations() {
        var graph = PoseGraphPlayer(initialNode: .clubSwing, seed: 777)
        var seenClubClips = Set<AnimationClipID>()

        for _ in 0..<720 {
            graph.step(dt: EscalationEngine.smoothStepSeconds)
            if let clip = graph.currentFrame?.clip, AnimationClipID.clubSubClips.contains(clip) {
                seenClubClips.insert(clip)
            }
        }

        XCTAssertEqual(
            seenClubClips,
            Set(AnimationClipID.clubSubClips),
            "Club activity should randomly mix across all 4 hand-drawn sub-animations"
        )
    }

    func testStandingToPointingAndAlertTransitionsAreHandDrawnWithoutSittingDown() {
        var graph = PoseGraphPlayer(initialNode: .standingIdle)
        graph.setDesiredNode(.standingPointing)

        var seenPointFrames = Set<Int>()
        for _ in 0..<30 {
            graph.step(dt: EscalationEngine.smoothStepSeconds)
            if let frame = graph.currentFrame, frame.clip == .bridgeWatchToPoint {
                seenPointFrames.insert(frame.frameIndex)
            }
            XCTAssertEqual(graph.standProgress, 1.0, accuracy: 0.001, "Standing <-> pointing must stay standing")
        }
        XCTAssertEqual(graph.currentNode, .standingPointing)
        XCTAssertEqual(seenPointFrames.count, AnimationClipID.bridgeWatchToPoint.frameCount)

        // Reverse directly back to standingIdle, then straight to standingAlert
        graph.setDesiredNode(.standingAlert)
        var sawReversePoint = false
        var sawAlertBridge = false
        for _ in 0..<45 {
            graph.step(dt: EscalationEngine.smoothStepSeconds)
            if let seg = graph.activeSegment {
                if seg.clip == .bridgeWatchToPoint && seg.reversed { sawReversePoint = true }
                if seg.clip == .bridgeWatchToAlert && !seg.reversed { sawAlertBridge = true }
            }
        }
        XCTAssertTrue(sawReversePoint, "Pointing -> alert should reverse bridgeWatchToPoint cleanly")
        XCTAssertTrue(sawAlertBridge, "StandingIdle -> alert should play bridgeWatchToAlert cleanly")
        XCTAssertEqual(graph.currentNode, .standingAlert)
    }

    func testClickReactionsAreSilentDoNotSnuffCandlesAndReturnSeamlessly() {
        var engine = EscalationEngine(seed: 11)
        XCTAssertEqual(engine.poseGraph.currentNode, .reading)
        XCTAssertNil(engine.cornerMessage)

        let reaction = engine.handleCornerClick()
        XCTAssertEqual(reaction, .lookUpConcerned)
        XCTAssertNil(engine.cornerMessage, "Clicking Blemmi must stay silent with no speech bubble")
        var sawConcernedClip = false
        for _ in 0..<140 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if engine.cornerClipFrame?.clip == .reactConcerned {
                sawConcernedClip = true
            }
            XCTAssertNil(engine.cornerMessage)
        }
        XCTAssertTrue(sawConcernedClip, "Should play drawn concerned-look reaction clip")
        XCTAssertEqual(engine.poseGraph.currentNode, .reading, "Should seamlessly return to reading hub after reaction")
        XCTAssertNil(engine.poseGraph.activeReaction)

        engine.triggerClickReaction(.shakeClub)
        XCTAssertNil(engine.cornerMessage, "Shake club reaction must not display a speech bubble")
        var sawShakeClip = false
        for _ in 0..<180 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if engine.cornerClipFrame?.clip == .reactShakeClub {
                sawShakeClip = true
            }
            XCTAssertNil(engine.cornerMessage)
        }
        XCTAssertTrue(sawShakeClip)
        XCTAssertEqual(engine.poseGraph.currentNode, .reading)

        var candleEngine = EscalationEngine(seed: 13)
        candleEngine.preferredScenario = .candlelight
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "youtube.com")
        for _ in 0..<7 {
            candleEngine.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<30 { candleEngine.stepAnimation(dt: EscalationEngine.smoothStepSeconds) }
        }
        let countBefore = candleEngine.stageActors.count
        let messageBefore = candleEngine.cornerMessage
        XCTAssertGreaterThan(countBefore, 3)

        let candleClickReaction = candleEngine.handleCornerClick()
        XCTAssertEqual(candleClickReaction, .lookUpConcerned)
        XCTAssertEqual(candleEngine.stageActors.count, countBefore, "Clicking must NOT snuff candles during Candlelight")
        XCTAssertEqual(candleEngine.cornerMessage, messageBefore, "Clicking must NOT overwrite cornerMessage during Candlelight")
    }

    func testCornerBlemmiStandsUpThroughDrawnEightCelSequenceAndPointsSmoothly() {
        var engine = EscalationEngine(seed: 5)
        let seatedScale = engine.cornerScale
        XCTAssertEqual(engine.cornerStandProgress, 0.0, accuracy: 0.001)

        engine.tick(evaluation: .distracted(reason: .disallowedApp(appName: "Discord")))
        var seenStandFrames = Set<Int>()
        var sawPointBridge = false
        for _ in 0..<110 {
            engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
            if let frame = engine.cornerClipFrame {
                if frame.clip == .bridgeRestToStand {
                    seenStandFrames.insert(frame.frameIndex)
                }
                if frame.clip == .bridgeWatchToPoint {
                    sawPointBridge = true
                }
            }
        }

        XCTAssertEqual(seenStandFrames.count, AnimationClipID.bridgeRestToStand.frameCount, "Stand-up should play all 8 drawn stout stand-up cels")
        XCTAssertTrue(sawPointBridge, "Warning tier should transition cleanly from standing to pointing via bridgeWatchToPoint")
        XCTAssertTrue(engine.poseGraph.currentNode.isStanding)
        XCTAssertEqual(engine.cornerStandProgress, 1.0, accuracy: 0.01)
        XCTAssertGreaterThan(engine.cornerScale, seatedScale + 0.18, "Standing Blemmi should grow visibly bigger when uncrouched")
    }

    func testBothBlockingTacticsWorkSeamlessly() {
        XCTAssertEqual(BlockingScenario.allCases, [.candlelight, .pyramid])
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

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
        XCTAssertGreaterThanOrEqual(maxCandles, 40)
        XCTAssertGreaterThanOrEqual(candles.effectiveDimOpacity, 0.94, "Candlelight should darken screen deeply enough to block content behind it")
        XCTAssertEqual(candles.cornerStandProgress, 0.0, accuracy: 0.01)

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
