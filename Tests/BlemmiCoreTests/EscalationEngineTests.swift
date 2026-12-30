import XCTest
@testable import BlemmiCore

final class EscalationEngineTests: XCTestCase {
    func testChillIdleFramesUseIntermediateTransitionsBetweenActivities() {
        var engine = EscalationEngine()
        var seenSprites = Set<CharacterID>()

        let totalSeconds = Int(CharacterID.seatedIdleTotalDuration.rounded(.up)) + 2
        for _ in 0..<totalSeconds {
            engine.tick(evaluation: .allowed)
            for _ in 0..<16 {
                engine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                seenSprites.insert(engine.cornerCharacter)
            }
        }

        XCTAssertEqual(engine.tier, .calm)
        XCTAssertTrue(seenSprites.contains(.blemmiWorking))
        XCTAssertTrue(seenSprites.contains(.blemmiWorkingFlip))
        XCTAssertTrue(seenSprites.contains(.blemmiReachScroll))
        XCTAssertTrue(seenSprites.contains(.blemmiSeatedRest))
        XCTAssertTrue(seenSprites.contains(.blemmiReachClub))
        XCTAssertTrue(seenSprites.contains(.blemmiTwirling))
        XCTAssertTrue(seenSprites.contains(.blemmiClubSwing))
        XCTAssertTrue(seenSprites.contains(.blemmiReachCup))
        XCTAssertTrue(seenSprites.contains(.blemmiCup))
        XCTAssertTrue(seenSprites.contains(.blemmiCupSip))
    }

    func testAllFourScenariosUseTightContactAndOrganicBudding() {
        let reason = DistractionReason.disallowedSite(appName: "Safari", domain: "x.com")

        // 1. Tightly stacked pyramid with exact point-space offsets
        var pyr = EscalationEngine()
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
        // Verify vertical spacing is tight (~102pt per tier, less than sprite height so feet sit directly on shoulders)
        XCTAssertLessThan(abs(midActors[0].offsetY - baseActors[0].offsetY), EscalationEngine.baseSpritePoints)
        XCTAssertEqual(topActor?.offsetY ?? 0, midActors[0].offsetY * 2, accuracy: 1.0)

        // 2. Bud & Catch uses 3-stage organic tumor budding (lump -> emerging face -> pinch-off) + throw
        var catchEngine = EscalationEngine()
        catchEngine.preferredScenario = .budAndCatch
        var sawLump = false
        var sawEmergingFace = false
        var sawPinch = false
        var sawThrow = false
        for _ in 0..<14 {
            catchEngine.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<16 {
                catchEngine.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                for a in catchEngine.stageActors {
                    if a.sprite == .blemmiBudLump { sawLump = true }
                    if a.sprite == .blemmiBud1 { sawEmergingFace = true }
                    if a.sprite == .blemmiBud2 { sawPinch = true }
                    if a.sprite == .blemmiThrow { sawThrow = true }
                }
            }
        }
        XCTAssertTrue(sawLump)
        XCTAssertTrue(sawEmergingFace)
        XCTAssertTrue(sawPinch)
        XCTAssertTrue(sawThrow)

        // 3. Bud & Swallow grows giant smoothly in the middle of the window
        var swallow = EscalationEngine()
        swallow.preferredScenario = .budAndSwallow
        var maxScale = 0.0
        var sawGulp = false
        for _ in 0..<18 {
            swallow.tick(evaluation: .distracted(reason: reason))
            for _ in 0..<16 {
                swallow.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                for actor in swallow.stageActors {
                    maxScale = max(maxScale, actor.scale)
                    if actor.sprite == .blemmiGulp1 || actor.sprite == .blemmiGulp2 {
                        sawGulp = true
                    }
                }
            }
        }
        XCTAssertTrue(sawGulp)
        XCTAssertGreaterThan(maxScale, 1.5)

        // 4. Angel Drop uses tight hand-to-shoulder contact and places Blemmis along bottom
        var angel = EscalationEngine()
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

    func testAllThreeExitsPreserveSnappyCartwheelAndSmoothOthers() {
        let reason = DistractionReason.disallowedApp(appName: "Discord")

        for exitMode in ExitChoreography.allCases {
            var engine = EscalationEngine()
            engine.preferredScenario = .pyramid
            engine.preferredExit = exitMode

            for _ in 0..<8 {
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
                case .swallowChain:
                    if engine.stageActors.contains(where: { ($0.sprite == .blemmiGulp1 || $0.sprite == .blemmiGulp2) && !$0.isSnappyStopMotion }) {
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
