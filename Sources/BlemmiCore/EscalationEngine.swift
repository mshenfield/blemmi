import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm seated Blemmi hangs out in the corner doing slow, laconic 12-16 fps activities.
    case calm = 0
    /// 1-3s off-task. Blemmi smoothly uncrouches via the Hub-Pose Graph and stands taller to warn you.
    case warning = 1
    /// 4-10s off-task. Screen dims gently and the active blocking tactic begins smoothly.
    case admonition = 2
    /// 11-20s off-task. Blocking tactic expands (more candles, deeper vines, flanking creepers, larger stacks).
    case multiplying = 3
    /// 21s+ off-task. Full cozy twilight / screen-covering vines, candles, creepers, or stack.
    case siege = 4

    public static func < (lhs: EscalationTier, rhs: EscalationTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Base screen dimming opacity (0.0 = clear, up to 0.52 = twilight).
    public var dimOpacity: Double {
        switch self {
        case .calm: return 0.0
        case .warning: return 0.0
        case .admonition: return 0.22
        case .multiplying: return 0.38
        case .siege: return 0.52
        }
    }
}

/// Choreographed blocking tactics played over the distracting window.
public enum BlockingScenario: String, Codable, CaseIterable, Identifiable, Sendable {
    case candlelight
    case borderCreep
    case cursorCreep
    case pyramid

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .candlelight: return "Candlelight"
        case .borderCreep: return "Border Creep"
        case .cursorCreep: return "Cursor Creep"
        case .pyramid: return "Growing Stack"
        }
    }

    public var summary: String {
        switch self {
        case .candlelight:
            return "Dims screen while corner Blemmi stays sitting & reading, sending out candle flames in quick succession."
        case .borderCreep:
            return "Illuminated gold-leaf acanthus vines creep inward from all four edges, scaling smoothly to the window."
        case .cursorCreep:
            return "Sneaky shield-peeking Blemmis slide in from the edges and stalk your mouse cursor."
        case .pyramid:
            return "Blemmis bound in from the edges, jump smoothly, and stack into bigger shapes until the screen is covered."
        }
    }
}

/// Dismissal choreography played when the user returns to work or closes the distracting window.
public enum ExitChoreography: String, Codable, CaseIterable, Identifiable, Sendable {
    case cartwheelOff
    case angelCarryOff

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .cartwheelOff: return "Cartwheel off"
        case .angelCarryOff: return "Angel carry"
        }
    }
}

/// A single animated actor or candle rendered on the full-screen transparent stage overlay.
/// Position = `(x * screenWidth + offsetX, y * screenHeight + offsetY)`.
public struct StageActor: Identifiable, Equatable, Sendable {
    public let id: String
    public var sprite: CharacterID
    public var x: Double
    public var y: Double
    public var offsetX: Double
    public var offsetY: Double
    public var scale: Double
    public var scaleX: Double
    public var scaleY: Double
    public var rotationDegrees: Double
    public var isFlipped: Bool
    public var caption: String?
    public var zIndex: Double
    /// When true (conjured candles / flames), renders a warm golden radial candlelight glow behind the sprite.
    public var hasCandleGlow: Bool
    /// `0.0` = solid sprite; `1.0` = pure glowing golden candle flame floating out from corner Blemmi,
    /// smoothly decreasing `1.0 -> 0.0` as the flame expands into a full flickering beeswax candle.
    public var orbPhase: Double
    /// Opacity for gentle fade-in / candle snuff-out.
    public var opacity: Double

    public init(
        id: String,
        sprite: CharacterID,
        x: Double,
        y: Double,
        offsetX: Double = 0.0,
        offsetY: Double = 0.0,
        scale: Double = 1.0,
        scaleX: Double = 1.0,
        scaleY: Double = 1.0,
        rotationDegrees: Double = 0.0,
        isFlipped: Bool = false,
        caption: String? = nil,
        zIndex: Double = 1.0,
        hasCandleGlow: Bool = false,
        orbPhase: Double = 0.0,
        opacity: Double = 1.0
    ) {
        self.id = id
        self.sprite = sprite
        self.x = x
        self.y = y
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.scale = scale
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.rotationDegrees = rotationDegrees
        self.isFlipped = isFlipped
        self.caption = caption
        self.zIndex = zIndex
        self.hasCandleGlow = hasCandleGlow
        self.orbPhase = orbPhase
        self.opacity = opacity
    }
}

private struct PokeWalker: Equatable, Sendable {
    let id: String
    let fromLeft: Bool
    let targetX: Double
    let targetY: Double
    var elapsed: Double
    let caption: String
}

private struct CursorCreeper: Equatable, Sendable {
    let id: String
    let slotIndex: Int
    var x: Double
    var y: Double
    var speedNorm: Double
    var age: Double
}

private struct ExitSnapshotActor: Equatable, Sendable {
    let id: String
    let isCandle: Bool
    let startX: Double
    let startY: Double
    let startOffsetX: Double
    let startOffsetY: Double
    let startScale: Double
    let goRight: Bool
}

/// Deterministic, 30 Hz physics + 12-16 fps Hub-Pose Transition Graph state machine:
/// - Seamless 12-16 fps optical-flow loops & bridges through canonical `.seatedRest` / `.standingIdle` hub poses
/// - Interactive click reactions (`lookUpConcerned`, `shakeClub`, `snuffCandle`) woven directly into the Pose Graph
/// - 4 configurable blocking tactics: Candlelight, Border Creep (scales to window), Cursor Creep, Growing Stack
/// - 2 configurable smooth 30 Hz exits: Cartwheel off and Angel carry
public struct EscalationEngine: Equatable, Sendable {
    public static let maxPokeActors = 8
    /// Smooth 30 Hz simulation step (33.3ms) for buttery motion across all animations.
    public static let smoothStepSeconds = 1.0 / 30.0
    /// Duration of each exit choreography before actors finish clearing.
    public static let exitDurationSeconds = 2.6
    /// Base sprite frame size in macOS points (must match StageOverlayView).
    public static let baseSpritePoints = 140.0
    /// Minimum & maximum seconds before calm Blemmi switches core activity (6–8 minutes, ~7 min average).
    public static let minActivitySwitchSeconds = 360.0
    public static let maxActivitySwitchSeconds = 480.0

    // Measured exact contact offsets (in points at baseSpritePoints = 140):
    private static let pyramidColStepX = 84.0
    private static let pyramidRowStepY = 104.0
    private static let angelGripOffsetY = -66.0

    public private(set) var tier: EscalationTier = .calm
    public private(set) var distractedStreakSeconds: Int = 0
    public private(set) var calmStreakSeconds: Int = 0
    public private(set) var cornerCharacter: CharacterID = .blemmiRead1
    public private(set) var cornerMessage: String? = nil
    public private(set) var activeReason: DistractionReason? = nil
    public private(set) var totalDistractionEpisodes: Int = 0

    /// Hub-Pose Transition Graph driving 12-16 fps corner loops, transitions, and click reactions.
    public private(set) var poseGraph = PoseGraphPlayer(initialNode: .reading)

    /// Corner Blemmi stand-up state (`0.0` = compact seated, `1.0` = uncrouched standing taller/bigger).
    public private(set) var cornerStandProgress: Double = 0.0
    public private(set) var cornerScale: Double = 0.88
    public private(set) var cornerScaleX: Double = 1.0
    public private(set) var cornerScaleY: Double = 1.0

    /// Live normalized screen coordinates of the corner Blemmi (updated by OverlayCoordinator, defaults bottom-right).
    public var cornerOriginX: Double = 0.90
    public var cornerOriginY: Double = 0.84

    /// Live normalized screen coordinates of the mouse cursor (updated by OverlayCoordinator).
    public var cursorX: Double = 0.50
    public var cursorY: Double = 0.45

    /// Illuminated Border Creep state (`0.0` = retracted off-edge, `1.0` = fully creeping inward to cover window).
    public private(set) var borderCreepProgress: Double = 0.0
    public private(set) var borderCreepTime: Double = 0.0

    /// Number of candles temporarily snuffed by click reactions during the current Candlelight episode.
    public private(set) var snuffedCandleCount: Int = 0

    public private(set) var currentSeatedActivity: SeatedActivity = .reading
    public private(set) var nextSeatedActivity: SeatedActivity? = nil
    public private(set) var activeScenario: BlockingScenario? = .candlelight
    public private(set) var activeExit: ExitChoreography? = nil
    public private(set) var stageActors: [StageActor] = []

    /// Configurable enabled blocking tactics and exits (defaults to all enabled).
    public var enabledScenarios: [BlockingScenario] = BlockingScenario.allCases
    public var enabledExits: [ExitChoreography] = ExitChoreography.allCases

    /// Optional forced scenario / exit for previewing a specific routine.
    public var preferredScenario: BlockingScenario? = nil
    public var preferredExit: ExitChoreography? = nil

    private var stepSeed: Int = 0
    private var rngState: UInt64 = 0x5EED_B1E3_2000
    private var activityElapsed: Double = 0.0
    private var currentActivityLimitSeconds: Double = 420.0
    private var warningAnimElapsed: Double = 0.0
    private var scenarioElapsed: Double = 0.0
    private var exitElapsed: Double = 0.0
    private var exitSnapshots: [ExitSnapshotActor] = []
    private var pokeWalkers: [PokeWalker] = []
    private var cursorCreepers: [CursorCreeper] = []
    private var cursorBonkTimer: Double = 0.0
    private var reactionMessageTimer: Double = 0.0
    private var recoveryMessageSecondsRemaining: Int = 0

    public init(seed: UInt64? = nil) {
        if let seed {
            self.rngState = seed == 0 ? 1 : seed
        } else {
            self.rngState = UInt64.random(in: 1...UInt64.max)
        }
        self.currentActivityLimitSeconds = Self.nextSwitchInterval(state: &self.rngState)
    }

    /// Current 12-16 fps clip frame for the corner companion (or `nil` during alert standing poses).
    public var cornerClipFrame: AnimationFrame? {
        poseGraph.currentFrame
    }

    /// True while an exit choreography (smooth cartwheel, angel carry, or retracting border vines) is playing out.
    public var isExiting: Bool {
        activeExit != nil || (tier == .calm && borderCreepProgress > 0.005)
    }

    /// True whenever the full-screen stage overlay has actors or illuminated border vines to display.
    public var hasStageVisuals: Bool {
        !stageActors.isEmpty || borderCreepProgress > 0.005
    }

    /// Effective screen dimming opacity (Candlelight dims deeper smoothly; Border Creep adds subtle manuscript twilight).
    public var effectiveDimOpacity: Double {
        if activeExit != nil {
            let fade = max(0.0, 1.0 - (exitElapsed / Self.exitDurationSeconds))
            let base = activeScenario == .candlelight ? 0.64 : tier.dimOpacity
            return base * fade
        }
        if tier == .calm && borderCreepProgress > 0.005 {
            return borderCreepProgress * 0.24
        }
        guard tier >= .admonition else { return tier.dimOpacity }
        if activeScenario == .candlelight {
            let ramp = easeInOutQuad(min(1.0, scenarioElapsed / 2.2))
            return lerp(0.18, 0.64, ramp)
        }
        if activeScenario == .borderCreep {
            return lerp(0.10, 0.34, borderCreepProgress)
        }
        return tier.dimOpacity
    }

    /// Advances the logical session evaluation by 1 second.
    /// Returns true if an escalation sound cue should fire.
    @discardableResult
    public mutating func tick(evaluation: EvaluationResult) -> Bool {
        stepSeed += 1

        switch evaluation {
        case .allowed:
            let wasDistracted = tier != .calm
            let hadActors = !stageActors.isEmpty
            distractedStreakSeconds = 0
            activeReason = nil
            tier = .calm

            if wasDistracted {
                calmStreakSeconds = 0
                cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.returnToTask, seed: stepSeed)
                recoveryMessageSecondsRemaining = 3

                if hadActors {
                    beginExitChoreography()
                } else {
                    stageActors.removeAll()
                    pokeWalkers.removeAll()
                    cursorCreepers.removeAll()
                }
            } else if recoveryMessageSecondsRemaining > 0 {
                recoveryMessageSecondsRemaining -= 1
                if recoveryMessageSecondsRemaining == 0 && reactionMessageTimer <= 0 {
                    cornerMessage = nil
                }
            } else {
                calmStreakSeconds += 1
            }
            syncPoseGraphTarget()
            updateCornerPosture()
            return false

        case .distracted(let reason):
            recoveryMessageSecondsRemaining = 0
            calmStreakSeconds = 0

            if activeExit != nil {
                activeExit = nil
                exitElapsed = 0
                exitSnapshots.removeAll()
            }

            if distractedStreakSeconds == 0 {
                totalDistractionEpisodes += 1
                scenarioElapsed = 0.0
                warningAnimElapsed = 0.0
                snuffedCandleCount = 0
                pokeWalkers.removeAll()
                cursorCreepers.removeAll()
                if let preferredScenario {
                    activeScenario = preferredScenario
                } else if !enabledScenarios.isEmpty {
                    activeScenario = enabledScenarios[max(0, totalDistractionEpisodes - 1) % enabledScenarios.count]
                } else {
                    activeScenario = nil
                }
            }

            distractedStreakSeconds += 1
            activeReason = reason

            let previousTier = tier
            let newTier = Self.tier(forDistractedSeconds: distractedStreakSeconds)
            tier = newTier

            switch newTier {
            case .calm:
                break
            case .warning:
                if previousTier == .calm || distractedStreakSeconds == 3 {
                    cornerMessage = warningLine(for: reason)
                }
            case .admonition:
                if previousTier < .admonition {
                    if let activeScenario {
                        cornerMessage = scenarioOpeningLine(for: activeScenario)
                    } else {
                        cornerMessage = AdmonitionLines.pick(from: CharacterID.blemmiPointing.quips, seed: stepSeed)
                    }
                }
            case .multiplying:
                if previousTier < .multiplying {
                    if activeScenario == .candlelight {
                        cornerMessage = "more light."
                    } else if activeScenario == .borderCreep {
                        cornerMessage = "more gold leaf."
                    } else if activeScenario == .cursorCreep {
                        cornerMessage = "whatcha clickin?"
                    } else {
                        cornerMessage = AdmonitionLines.pick(from: CharacterID.blemmiCharging.quips, seed: stepSeed)
                    }
                }
            case .siege:
                if previousTier < .siege || distractedStreakSeconds % 7 == 0 {
                    if activeScenario == .candlelight {
                        cornerMessage = "cozy."
                    } else if activeScenario == .borderCreep {
                        cornerMessage = "illuminated."
                    } else {
                        cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.siegeLines, seed: stepSeed)
                    }
                }
            }

            syncPoseGraphTarget()
            updateCornerPosture()
            rebuildStageActors(dt: 0.0)
            return newTier > previousTier
        }
    }

    /// Advances smooth 30 Hz physics, 12-16 fps Hub-Pose Graph, border vines, cursor creepers, and exits.
    public mutating func stepAnimation(dt: Double = EscalationEngine.smoothStepSeconds) {
        if reactionMessageTimer > 0 {
            reactionMessageTimer = max(0.0, reactionMessageTimer - dt)
            if reactionMessageTimer == 0 && tier == .calm && recoveryMessageSecondsRemaining == 0 {
                cornerMessage = nil
            }
        }
        if cursorBonkTimer > 0 {
            cursorBonkTimer = max(0.0, cursorBonkTimer - dt)
        }

        // Advance illuminated border creep smoothly (grows inward during .borderCreep, retracts when calm)
        let shouldGrowBorder = (tier >= .admonition && activeScenario == .borderCreep && activeExit == nil)
        if shouldGrowBorder {
            borderCreepTime += dt
            borderCreepProgress = min(1.0, borderCreepProgress + dt / 12.5)
        } else if borderCreepProgress > 0 {
            borderCreepTime += dt
            borderCreepProgress = max(0.0, borderCreepProgress - dt / 1.5)
        }

        // Sync target pose node and step 12-16 fps Hub-Pose Graph
        syncPoseGraphTarget()
        poseGraph.step(dt: dt)

        // Advance any bounding poked Blemmis
        for i in pokeWalkers.indices {
            pokeWalkers[i].elapsed += dt
        }

        if activeExit != nil {
            exitElapsed += dt
            if exitElapsed >= Self.exitDurationSeconds {
                activeExit = nil
                exitElapsed = 0
                exitSnapshots.removeAll()
                stageActors.removeAll()
                pokeWalkers.removeAll()
                cursorCreepers.removeAll()
            } else {
                rebuildExitActors()
            }
            if tier == .calm && !poseGraph.isTransitioningOrReacting {
                advanceCalmActivityClock(dt: dt)
            }
            updateCornerPosture()
            return
        }

        if tier == .calm {
            if !poseGraph.isTransitioningOrReacting {
                advanceCalmActivityClock(dt: dt)
            }
            updateCornerPosture()
            return
        }

        warningAnimElapsed += dt
        if tier >= .admonition {
            scenarioElapsed += dt
            rebuildStageActors(dt: dt)
        } else if !pokeWalkers.isEmpty {
            rebuildStageActors(dt: dt)
        }
        updateCornerPosture()
    }

    /// Context-aware click handler for clicking corner Blemmi in ANY state (calm or distracted).
    /// Seamlessly queues the appropriate 16 fps reaction clip through the Hub-Pose Graph.
    @discardableResult
    public mutating func handleCornerClick() -> ClickReactionKind {
        stepSeed += 5

        let chosen: ClickReactionKind
        if tier >= .admonition && activeScenario == .candlelight {
            chosen = .snuffCandle
            snuffedCandleCount += 1
        } else if tier >= .admonition && activeScenario == .cursorCreep {
            chosen = .shakeClub
            cursorBonkTimer = 0.72
        } else if tier >= .admonition && activeScenario == .borderCreep {
            chosen = .lookUpConcerned
        } else if tier >= .warning {
            chosen = .shakeClub
            _ = pokeFigure()
        } else if currentSeatedActivity == .clubSwing {
            chosen = .shakeClub
        } else {
            chosen = .lookUpConcerned
        }

        triggerClickReaction(chosen)
        return chosen
    }

    /// Triggers a specific click reaction directly in the Hub-Pose Transition Graph.
    public mutating func triggerClickReaction(_ reaction: ClickReactionKind) {
        stepSeed += 3
        poseGraph.triggerReaction(reaction)
        cornerMessage = AdmonitionLines.pick(from: reaction.quips, seed: stepSeed)
        reactionMessageTimer = reaction.clip.duration + 0.8
        if reaction == .snuffCandle && tier >= .admonition && activeScenario == .candlelight {
            rebuildStageActors(dt: 0.0)
        }
        updateCornerPosture()
    }

    /// Triggers a subtle jolt/bonk reaction when the user clicks while Cursor Creep is active.
    public mutating func notifyCursorClick() {
        guard tier >= .admonition, activeScenario == .cursorCreep else { return }
        cursorBonkTimer = 0.65
        if poseGraph.activeReaction == nil {
            triggerClickReaction(.shakeClub)
        }
        rebuildStageActors(dt: 0.0)
    }

    /// Clicking/poking corner Blemmi during stacks dispatches a real Blemmi that bounds in from a screen edge.
    @discardableResult
    public mutating func pokeFigure() -> StageActor? {
        guard tier >= .warning else { return nil }
        guard pokeWalkers.count < Self.maxPokeActors else {
            cornerMessage = "full."
            return nil
        }
        stepSeed += 7
        let idx = pokeWalkers.count
        let fromLeft = idx % 2 == 0
        let targetX = 0.16 + Double((idx * 29 + stepSeed * 11) % 68) / 100.0
        let targetY = 0.78 - Double(idx % 3) * 0.08
        let walker = PokeWalker(
            id: "poke-\(idx)-\(stepSeed)",
            fromLeft: fromLeft,
            targetX: targetX,
            targetY: targetY,
            elapsed: 0.0,
            caption: AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed)
        )
        pokeWalkers.append(walker)
        cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed + 1)
        updateCornerPosture()
        rebuildStageActors(dt: 0.0)
        return stageActors.last
    }

    /// Manually triggers a dismissal exit (useful for previews and tests).
    public mutating func triggerExit(_ choreography: ExitChoreography? = nil) {
        if let choreography {
            preferredExit = choreography
        }
        tier = .calm
        distractedStreakSeconds = 0
        if !stageActors.isEmpty {
            beginExitChoreography()
        }
    }

    /// Resets the engine completely (e.g. session stopped).
    public mutating func reset() {
        tier = .calm
        distractedStreakSeconds = 0
        calmStreakSeconds = 0
        poseGraph.reset(to: PoseNode(activity: currentSeatedActivity))
        cornerStandProgress = 0.0
        cornerScale = 0.88
        cornerScaleX = 1.0
        cornerScaleY = 1.0
        borderCreepProgress = 0.0
        borderCreepTime = 0.0
        snuffedCandleCount = 0
        activityElapsed = 0
        nextSeatedActivity = nil
        warningAnimElapsed = 0
        cornerCharacter = currentSeatedActivity.sampleSprite(atTime: 0)
        cornerMessage = nil
        activeReason = nil
        activeExit = nil
        scenarioElapsed = 0
        exitElapsed = 0
        cursorBonkTimer = 0.0
        reactionMessageTimer = 0.0
        exitSnapshots.removeAll()
        stageActors.removeAll()
        pokeWalkers.removeAll()
        cursorCreepers.removeAll()
        recoveryMessageSecondsRemaining = 0
    }

    public static func tier(forDistractedSeconds seconds: Int) -> EscalationTier {
        switch seconds {
        case ...0: return .calm
        case 1...3: return .warning
        case 4...10: return .admonition
        case 11...20: return .multiplying
        default: return .siege
        }
    }

    public static func scenarioForEpisode(_ episode: Int) -> BlockingScenario {
        let all = BlockingScenario.allCases
        return all[max(0, episode - 1) % all.count]
    }

    // MARK: - Hub-Pose Graph Synchronization & ~7-Min Core Activity Scheduler

    private var staysSeatedForActiveTactic: Bool {
        tier >= .admonition && (activeScenario == .candlelight || activeScenario == .borderCreep)
    }

    private mutating func syncPoseGraphTarget() {
        if tier >= .warning && !staysSeatedForActiveTactic {
            poseGraph.setDesiredNode(.standingIdle)
        } else if staysSeatedForActiveTactic {
            // Stays calmly sitting & reading while candles or vines cover the screen
            poseGraph.setDesiredNode(.reading)
        } else {
            poseGraph.setDesiredNode(PoseNode(activity: currentSeatedActivity))
        }
    }

    private mutating func advanceCalmActivityClock(dt: Double) {
        activityElapsed += dt
        if activityElapsed >= currentActivityLimitSeconds {
            let others = SeatedActivity.allCases.filter { $0 != currentSeatedActivity }
            let idx = Int(Self.nextRandom(&rngState) % UInt64(others.count))
            let chosen = others[idx]
            nextSeatedActivity = chosen
            currentSeatedActivity = chosen
            activityElapsed = 0.0
            currentActivityLimitSeconds = Self.nextSwitchInterval(state: &rngState)
            poseGraph.setDesiredNode(PoseNode(activity: chosen))
        } else if !poseGraph.isTransitioningOrReacting {
            nextSeatedActivity = nil
        }
    }

    private mutating func updateCornerPosture() {
        cornerStandProgress = poseGraph.standProgress
        let p = easeInOutQuad(cornerStandProgress)
        cornerScale = lerp(0.88, 1.16, p)
        cornerScaleX = 1.0
        cornerScaleY = 1.0

        // Keep fallback CharacterID synced with the active PoseGraph node / clip
        if let seg = poseGraph.activeSegment {
            switch seg.clip {
            case .reactConcerned:
                cornerCharacter = .blemmiConcernedUp
            case .reactShakeClub:
                cornerCharacter = (Int(poseGraph.segmentElapsed * 10.0) % 2 == 0) ? .blemmiShakeClub1 : .blemmiShakeClub2
            case .reactSnuffCandle:
                cornerCharacter = poseGraph.segmentElapsed < 0.55 ? .blemmiSnuffCandle1 : .blemmiSnuffCandle2
            case .bridgeRestToStand:
                cornerCharacter = .blemmiBrace
            case .bridgeRestToRead:
                cornerCharacter = .blemmiReachScroll
            case .bridgeRestToClub:
                cornerCharacter = .blemmiReachClub
            case .bridgeRestToCup:
                cornerCharacter = .blemmiReachCup
            default:
                cornerCharacter = .blemmiSeatedRest
            }
            return
        }

        switch poseGraph.currentNode {
        case .seatedRest:
            cornerCharacter = .blemmiSeatedRest
        case .reading:
            cornerCharacter = SeatedActivity.reading.sampleSprite(atTime: poseGraph.loopElapsed)
        case .clubSwing:
            cornerCharacter = SeatedActivity.clubSwing.sampleSprite(atTime: poseGraph.loopElapsed)
        case .cupSip:
            cornerCharacter = SeatedActivity.cupSip.sampleSprite(atTime: poseGraph.loopElapsed)
        case .standingIdle:
            switch tier {
            case .calm:
                cornerCharacter = .blemmiDone
            case .warning:
                let cycle = warningAnimElapsed.truncatingRemainder(dividingBy: 2.2)
                cornerCharacter = cycle > 1.55 ? .blemmiPointing : .blemmiWatching
            case .admonition:
                cornerCharacter = .blemmiPointing
            case .multiplying, .siege:
                let beat = Int(warningAnimElapsed * 1.4) % 3
                cornerCharacter = beat == 0 ? .blemmiCharging : (beat == 1 ? .blemmiPointing : .blemmiWatching)
            }
        }
    }

    // MARK: - Blocking Tactics (Zero Pop-Ins, Smooth 30 Hz Motion)

    private mutating func rebuildStageActors(dt: Double) {
        var actors: [StageActor] = []

        if tier >= .admonition, let activeScenario {
            switch activeScenario {
            case .candlelight:
                actors = buildCandlelightActors(t: scenarioElapsed)
            case .borderCreep:
                // Border Creep renders scalable illuminated vines directly via BorderCreepOverlayView
                actors = []
            case .cursorCreep:
                actors = buildCursorCreepActors(t: scenarioElapsed, dt: dt)
            case .pyramid:
                actors = buildGrowingStackActors(t: scenarioElapsed)
            }
        }

        // Render poked Blemmis bounding smoothly in from off-screen edges
        for (idx, walker) in pokeWalkers.enumerated() {
            let hopDur = 0.95
            let rawP = min(1.0, walker.elapsed / hopDur)
            let startX = walker.fromLeft ? -0.08 : 1.08
            let curX = lerp(startX, walker.targetX, easeOutCubic(rawP))
            if rawP < 1.0 {
                let h = hopInFrame(progress: rawP, facingRight: walker.fromLeft)
                actors.append(StageActor(
                    id: walker.id,
                    sprite: h.sprite,
                    x: curX,
                    y: walker.targetY,
                    offsetY: h.arcY,
                    scale: 1.05,
                    scaleX: h.scaleX,
                    scaleY: h.scaleY,
                    rotationDegrees: h.tiltDeg,
                    isFlipped: h.flipped,
                    caption: rawP > 0.35 ? walker.caption : nil,
                    zIndex: 8.0 + Double(idx) * 0.1
                ))
            } else {
                let sway = sin((walker.elapsed - hopDur) * 2.2 + Double(idx)) * 2.5
                actors.append(StageActor(
                    id: walker.id,
                    sprite: (Int(walker.elapsed * 1.1 + Double(idx)) % 2 == 0) ? .blemmiWatching : .blemmiPointing,
                    x: walker.targetX,
                    y: walker.targetY,
                    scale: 1.05,
                    rotationDegrees: sway,
                    isFlipped: !walker.fromLeft,
                    caption: walker.elapsed < 3.5 ? walker.caption : nil,
                    zIndex: 8.0 + Double(idx) * 0.1
                ))
            }
        }

        stageActors = actors
    }

    /// Blocking Tactic 1 (Candlelight):
    /// Corner Blemmi stays sitting & reading while launching glowing golden candle flames in quick succession
    /// across the dimmed screen. Clicking corner Blemmi triggers the candle-snuff reaction and snuffs lit candles.
    private func buildCandlelightActors(t: Double) -> [StageActor] {
        let candleSlots: [(x: Double, y: Double, scale: Double)] = [
            (0.74, 0.72, 0.80), (0.62, 0.64, 0.78), (0.50, 0.54, 0.84),
            (0.38, 0.66, 0.76), (0.70, 0.46, 0.76), (0.56, 0.36, 0.78),
            (0.42, 0.42, 0.80), (0.28, 0.54, 0.78), (0.78, 0.28, 0.74),
            (0.64, 0.20, 0.74), (0.48, 0.22, 0.76), (0.32, 0.28, 0.76),
            (0.18, 0.40, 0.78), (0.22, 0.72, 0.80), (0.52, 0.78, 0.82),
            (0.66, 0.82, 0.78), (0.36, 0.82, 0.78), (0.14, 0.62, 0.78),
            (0.12, 0.24, 0.74), (0.84, 0.56, 0.76), (0.86, 0.16, 0.72),
            (0.72, 0.12, 0.72), (0.56, 0.12, 0.74), (0.40, 0.14, 0.74),
            (0.24, 0.14, 0.74), (0.08, 0.44, 0.76), (0.10, 0.80, 0.80),
            (0.46, 0.66, 0.82), (0.60, 0.50, 0.80), (0.28, 0.38, 0.78)
        ]

        let candleSprites: [CharacterID] = [.candle1, .candle2, .candle3]
        let cadence = 0.32
        let floatDuration = 0.78
        let startX = cornerOriginX
        let startY = cornerOriginY

        let launchedTotal = min(candleSlots.count, Int(t / cadence) + 1)
        let activeVisibleCount = max(0, launchedTotal - snuffedCandleCount)

        var result: [StageActor] = []
        for idx in 0..<activeVisibleCount {
            let launchAt = Double(idx) * cadence
            guard t >= launchAt else { break }

            let slot = candleSlots[idx]
            let age = t - launchAt
            let flameIdx = Int(t * 4.5 + Double(idx) * 1.7) % candleSprites.count

            if age < floatDuration {
                let rawP = age / floatDuration
                let p = easeOutCubic(rawP)
                let curX = lerp(startX, slot.x, p)
                let arcLift = sin(rawP * .pi) * 0.08
                let curY = lerp(startY, slot.y, p) - arcLift
                let orbPhase = rawP < 0.50 ? 1.0 : max(0.0, 1.0 - (rawP - 0.50) / 0.50)
                let curScale = lerp(0.22, slot.scale, easeOutCubic(rawP))

                result.append(StageActor(
                    id: "candle-\(idx)",
                    sprite: candleSprites[flameIdx],
                    x: curX,
                    y: curY,
                    scale: curScale,
                    isFlipped: idx % 2 == 1,
                    zIndex: 5.0 + Double(idx) * 0.01,
                    hasCandleGlow: true,
                    orbPhase: orbPhase,
                    opacity: min(1.0, age / 0.12)
                ))
            } else {
                result.append(StageActor(
                    id: "candle-\(idx)",
                    sprite: candleSprites[flameIdx],
                    x: slot.x,
                    y: slot.y,
                    scale: slot.scale,
                    isFlipped: idx % 2 == 1,
                    zIndex: 1.5 + slot.y * 2.0,
                    hasCandleGlow: true,
                    orbPhase: 0.0,
                    opacity: 1.0
                ))
            }
        }

        return result
    }

    /// Blocking Tactic 3 (Cursor Creep):
    /// Sneaky shield-peeking Blemmis slide smoothly in from screen edges (zero pop-in) and stealthily stalk
    /// your live mouse cursor from the side, flipping automatically to peer right at whatever you point at.
    private mutating func buildCursorCreepActors(t: Double, dt: Double) -> [StageActor] {
        // Spawn up to 3 flanking creepers as distraction deepens
        let desiredCount: Int
        if t >= 10.5 {
            desiredCount = 3
        } else if t >= 5.0 {
            desiredCount = 2
        } else {
            desiredCount = 1
        }

        while cursorCreepers.count < desiredCount {
            let slot = cursorCreepers.count
            let startX: Double
            let startY: Double
            switch slot {
            case 0:
                startX = cursorX >= 0.5 ? 1.08 : -0.08
                startY = max(0.15, min(0.85, cursorY))
            case 1:
                startX = cursorX >= 0.5 ? -0.08 : 1.08
                startY = max(0.18, min(0.82, cursorY + 0.08))
            default:
                startX = max(0.15, min(0.85, cursorX))
                startY = -0.10
            }
            cursorCreepers.append(CursorCreeper(
                id: "cursor-creeper-\(slot)",
                slotIndex: slot,
                x: startX,
                y: startY,
                speedNorm: slot == 0 ? 3.2 : (slot == 1 ? 2.4 : 2.0),
                age: 0.0
            ))
        }

        var result: [StageActor] = []
        let stepDt = dt > 0 ? dt : 0.0
        let bonking = cursorBonkTimer > 0.01

        for i in cursorCreepers.indices {
            cursorCreepers[i].age += stepDt
            let slot = cursorCreepers[i].slotIndex

            // Target offset hugging the cursor cleanly without overlapping each other or the pointer tip
            let desiredOffsetX: Double
            let desiredOffsetY: Double
            switch slot {
            case 0:
                desiredOffsetX = cursorX > 0.22 ? -0.095 : 0.095
                desiredOffsetY = 0.02
            case 1:
                desiredOffsetX = cursorX < 0.78 ? 0.105 : -0.105
                desiredOffsetY = 0.03
            default:
                desiredOffsetX = 0.0
                desiredOffsetY = cursorY > 0.24 ? -0.13 : 0.13
            }

            let targetX = max(0.06, min(0.94, cursorX + desiredOffsetX))
            let targetY = max(0.08, min(0.90, cursorY + desiredOffsetY))

            let dx = targetX - cursorCreepers[i].x
            let dy = targetY - cursorCreepers[i].y
            let dist = sqrt(dx * dx + dy * dy)

            if stepDt > 0 {
                // Smooth exponential creep toward cursor
                let follow = 1.0 - exp(-cursorCreepers[i].speedNorm * stepDt)
                cursorCreepers[i].x += dx * follow
                cursorCreepers[i].y += dy * follow
            }

            let facingRight = (cursorX >= cursorCreepers[i].x)
            let movingFactor = min(1.0, dist * 12.0)
            let sneakBob = -abs(sin(cursorCreepers[i].age * 7.5 + Double(slot) * 1.4)) * 10.0 * movingFactor
            let bonkHop = bonking ? -abs(sin(cursorBonkTimer * .pi * 4.0)) * 18.0 : 0.0
            let tilt = (facingRight ? 4.0 : -4.0) * movingFactor + (bonking ? sin(cursorBonkTimer * 30.0) * 12.0 : sin(cursorCreepers[i].age * 2.0 + Double(slot)) * 1.8)
            let sx = bonking ? (1.0 + sin(cursorBonkTimer * 24.0) * 0.08) : 1.0
            let sy = bonking ? (1.0 - sin(cursorBonkTimer * 24.0) * 0.08) : 1.0

            let caption: String?
            if bonking && slot == 0 {
                caption = "bonk?"
            } else if slot == 0 && cursorCreepers[i].age > 0.9 && cursorCreepers[i].age < 3.6 {
                caption = "whatcha clickin?"
            } else if slot == 1 && cursorCreepers[i].age > 0.8 && cursorCreepers[i].age < 2.8 {
                caption = "peek."
            } else {
                caption = nil
            }

            result.append(StageActor(
                id: cursorCreepers[i].id,
                sprite: .blemmiPeekCursor,
                x: cursorCreepers[i].x,
                y: cursorCreepers[i].y,
                offsetY: sneakBob + bonkHop,
                scale: slot == 0 ? 0.94 : 0.84,
                scaleX: sx,
                scaleY: sy,
                rotationDegrees: tilt,
                isFlipped: !facingRight,
                caption: caption,
                zIndex: 6.5 + Double(slot) * 0.2
            ))
        }

        return result
    }

    /// Blocking Tactic 4 (Growing Stack):
    /// Blemmis bound cleanly in from left/right off-screen edges, crouch-launch with squash-and-stretch,
    /// and keep stacking into bigger and bigger tight shoulder-to-shoulder shapes (up to 28 Blemmis).
    private func buildGrowingStackActors(t: Double) -> [StageActor] {
        let orderedGrid: [(col: Double, row: Int)] = [
            // Wave 1: 3-2-1
            (-1.0, 0), (0.0, 0), (1.0, 0),
            (-0.5, 1), (0.5, 1),
            (0.0, 2),
            // Wave 2: expand outward to 5-4-3-2-1
            (-2.0, 0), (2.0, 0),
            (-1.5, 1), (1.5, 1),
            (-1.0, 2), (1.0, 2),
            (-0.5, 3), (0.5, 3),
            (0.0, 4),
            // Wave 3: expand outward to 7-6-5-4-3 covering full screen
            (-3.0, 0), (3.0, 0),
            (-2.5, 1), (2.5, 1),
            (-2.0, 2), (2.0, 2),
            (-1.5, 3), (1.5, 3),
            (-1.0, 4), (1.0, 4),
            (-4.0, 0), (4.0, 0),
            (-3.5, 1), (3.5, 1)
        ]

        let colStep = Self.pyramidColStepX
        let rowStep = Self.pyramidRowStepY
        let anchorX = 0.50
        let anchorY = 0.84

        var result: [StageActor] = []
        let spawnCadence = 0.90

        for (idx, item) in orderedGrid.enumerated() {
            let enterAt = Double(idx) * spawnCadence
            guard t >= enterAt else { break }

            let localT = t - enterAt
            let fromLeft = item.col < 0 || (item.col == 0 && idx % 2 == 0)
            let targetOffX = item.col * colStep
            let targetOffY = -Double(item.row) * rowStep

            let entryDur = 0.85
            let crouchDur = 0.20
            let jumpDur = 0.62 + Double(item.row) * 0.08
            let settleDur = 0.18

            let startEdgeX = fromLeft ? -0.07 : 1.07
            let launchX = anchorX
            let launchOffX = targetOffX + (fromLeft ? -90.0 : 90.0)

            let actorX: Double
            let actorOffX: Double
            let actorOffY: Double
            let sprite: CharacterID
            let sX: Double
            let sY: Double
            let rot: Double
            let flipped: Bool
            var caption: String? = nil

            if localT < entryDur {
                let rawP = localT / entryDur
                let p = easeOutCubic(rawP)
                let h = hopInFrame(progress: rawP, facingRight: fromLeft)
                actorX = lerp(startEdgeX, launchX, p)
                actorOffX = lerp(0.0, launchOffX, p)
                actorOffY = h.arcY
                sprite = h.sprite
                sX = h.scaleX
                sY = h.scaleY
                rot = h.tiltDeg
                flipped = h.flipped
            } else if localT < entryDur + crouchDur {
                let cp = easeInOutQuad((localT - entryDur) / crouchDur)
                actorX = launchX
                actorOffX = launchOffX
                actorOffY = lerp(0.0, 10.0, cp)
                sprite = .blemmiBrace
                sX = lerp(1.0, 1.10, cp)
                sY = lerp(1.0, 0.84, cp)
                rot = 0
                flipped = !fromLeft
            } else if localT < entryDur + crouchDur + jumpDur {
                let rawP = (localT - entryDur - crouchDur) / jumpDur
                let p = easeInOutQuad(rawP)
                actorX = launchX
                actorOffX = lerp(launchOffX, targetOffX, p)
                let peakExtra = 85.0 + Double(item.row) * 24.0
                let arcLift = sin(rawP * .pi) * peakExtra
                actorOffY = lerp(10.0, targetOffY, p) - arcLift
                let takeoffStretch = sin(min(1.0, rawP * 2.5) * .pi)
                sX = lerp(1.0, 0.91, takeoffStretch)
                sY = lerp(1.0, 1.10, takeoffStretch)
                sprite = rawP < 0.7 ? .blemmiCharging : .blemmiBrace
                rot = (fromLeft ? 1.0 : -1.0) * sin(rawP * .pi) * 11.0
                flipped = !fromLeft
            } else if localT < entryDur + crouchDur + jumpDur + settleDur {
                let sp = (localT - entryDur - crouchDur - jumpDur) / settleDur
                let squash = sin(sp * .pi)
                actorX = launchX
                actorOffX = targetOffX
                actorOffY = targetOffY + squash * 6.0
                sprite = .blemmiBrace
                sX = 1.0 + squash * 0.08
                sY = 1.0 - squash * 0.09
                rot = 0
                flipped = false
            } else {
                let settledT = localT - (entryDur + crouchDur + jumpDur + settleDur)
                let isCurrentPeak = (idx == 5 && t < 13.0) || (idx == 14)
                actorX = anchorX
                actorOffX = targetOffX
                actorOffY = targetOffY
                sX = 1.0
                sY = 1.0
                if isCurrentPeak {
                    let beat = Int(settledT * 0.9) % 3
                    sprite = (beat == 0) ? .blemmiPointing : (beat == 1 ? .blemmiWatching : .blemmiCharging)
                    rot = sin(settledT * 2.0) * 2.5
                    caption = "hup. stack."
                } else {
                    sprite = .blemmiBrace
                    rot = sin(settledT * 1.6 + Double(idx) * 1.3) * 1.6
                    caption = (idx == 1 && t < 5.0) ? "oof." : nil
                }
                flipped = isCurrentPeak && Int(settledT * 0.45) % 2 == 1
            }

            result.append(StageActor(
                id: "stack-\(idx)",
                sprite: sprite,
                x: actorX,
                y: anchorY,
                offsetX: actorOffX,
                offsetY: actorOffY,
                scale: 1.0,
                scaleX: sX,
                scaleY: sY,
                rotationDegrees: rot,
                isFlipped: flipped,
                caption: caption,
                zIndex: Double(item.row) + 1.0 + Double(idx) * 0.01
            ))
        }

        return result
    }

    /// Clean two-bound hop arrival from off-screen edge.
    private func hopInFrame(
        progress: Double,
        facingRight: Bool
    ) -> (sprite: CharacterID, arcY: Double, scaleX: Double, scaleY: Double, tiltDeg: Double, flipped: Bool) {
        let hopWave = abs(sin(progress * .pi * 2.0))
        let arcY = -hopWave * 36.0
        let scaleX = lerp(1.06, 0.94, hopWave)
        let scaleY = lerp(0.92, 1.07, hopWave)
        let sprite: CharacterID = hopWave > 0.25 ? .blemmiWatching : .blemmiBrace
        let tiltDeg = (facingRight ? 6.0 : -6.0) * hopWave
        return (sprite, arcY, scaleX, scaleY, tiltDeg, !facingRight)
    }

    // MARK: - Dismissal Exits (Smooth 30 Hz Cartwheel Preserving Proportion OR Smooth Angel Carry)

    private mutating func beginExitChoreography() {
        let relevant = stageActors.filter { $0.sprite.kind == .blemmye || $0.sprite.kind == .candle }
        guard !relevant.isEmpty else {
            stageActors.removeAll()
            pokeWalkers.removeAll()
            cursorCreepers.removeAll()
            activeExit = nil
            return
        }

        let hasBlemmis = relevant.contains { $0.sprite.kind == .blemmye }
        let chosen: ExitChoreography
        if let preferredExit {
            chosen = preferredExit
        } else if !enabledExits.isEmpty {
            chosen = enabledExits[Int(Self.nextRandom(&rngState) % UInt64(enabledExits.count))]
        } else if !hasBlemmis {
            chosen = .cartwheelOff
        } else {
            stageActors.removeAll()
            pokeWalkers.removeAll()
            cursorCreepers.removeAll()
            activeExit = nil
            return
        }

        activeExit = chosen
        exitElapsed = 0.0
        exitSnapshots = relevant.map { actor in
            ExitSnapshotActor(
                id: actor.id,
                isCandle: actor.sprite.kind == .candle,
                startX: actor.x,
                startY: actor.y,
                startOffsetX: actor.offsetX,
                startOffsetY: actor.offsetY,
                startScale: actor.scale,
                goRight: (actor.x + actor.offsetX / 1400.0) >= 0.50
            )
        }
        rebuildExitActors()
    }

    private mutating func rebuildExitActors() {
        guard let exit = activeExit else { return }
        let p = min(1.0, exitElapsed / Self.exitDurationSeconds)
        let candleFade = max(0.0, 1.0 - p * 1.8)

        let candleSnaps = exitSnapshots.filter(\.isCandle)
        let blemmiSnaps = exitSnapshots.filter { !$0.isCandle }

        var actors: [StageActor] = []

        if candleFade > 0.01 {
            let cSprites: [CharacterID] = [.candle1, .candle2, .candle3]
            for (cIdx, snap) in candleSnaps.enumerated() {
                actors.append(StageActor(
                    id: snap.id,
                    sprite: cSprites[Int(exitElapsed * 4.5 + Double(cIdx)) % 3],
                    x: snap.startX,
                    y: snap.startY,
                    offsetX: snap.startOffsetX,
                    offsetY: snap.startOffsetY,
                    scale: snap.startScale,
                    zIndex: 1.5,
                    hasCandleGlow: true,
                    opacity: candleFade
                ))
            }
        }

        switch exit {
        case .cartwheelOff:
            let travelP = easeInOutQuad(p)
            for (idx, snap) in blemmiSnaps.enumerated() {
                let targetX = snap.goRight ? 1.18 : -0.18
                let x = lerp(snap.startX, targetX, travelP)
                let offX = lerp(snap.startOffsetX, 0.0, travelP)
                let y = lerp(snap.startY, min(0.86, max(0.60, snap.startY)), travelP)
                let dir = snap.goRight ? 1.0 : -1.0
                let rollDegrees = dir * (travelP * 720.0 + Double(idx) * 35.0)
                let bounceY = -abs(sin(travelP * .pi * 4.0)) * 18.0
                let offY = lerp(snap.startOffsetY, 0.0, travelP) + bounceY

                actors.append(StageActor(
                    id: snap.id,
                    sprite: .blemmiCartwheel1,
                    x: x,
                    y: y,
                    offsetX: offX,
                    offsetY: offY,
                    scale: snap.startScale,
                    scaleX: 1.0,
                    scaleY: 1.0,
                    rotationDegrees: rollDegrees,
                    isFlipped: !snap.goRight,
                    caption: (idx == 0 && p < 0.45) ? "whee." : nil,
                    zIndex: 3.0 + Double(idx) * 0.1
                ))
            }

        case .angelCarryOff:
            let flap: CharacterID = (Int(exitElapsed * 4.8) % 2 == 0) ? .angelCarry1 : .angelCarry2
            for (idx, snap) in blemmiSnaps.enumerated() {
                if p < 0.36 {
                    let downP = easeOutCubic(p / 0.36)
                    let angelY = lerp(-0.16, snap.startY, downP)
                    let angelOffY = lerp(0.0, snap.startOffsetY + Self.angelGripOffsetY, downP)
                    actors.append(StageActor(
                        id: snap.id,
                        sprite: .blemmiWatching,
                        x: snap.startX,
                        y: snap.startY,
                        offsetX: snap.startOffsetX,
                        offsetY: snap.startOffsetY,
                        scale: snap.startScale,
                        zIndex: 2.0
                    ))
                    actors.append(StageActor(
                        id: "exit-angel-\(idx)",
                        sprite: flap,
                        x: snap.startX,
                        y: angelY,
                        offsetX: snap.startOffsetX,
                        offsetY: angelOffY,
                        scale: 1.12,
                        caption: (idx == 0 && downP > 0.5) ? "up." : nil,
                        zIndex: 4.0 + Double(idx) * 0.1
                    ))
                } else {
                    let upP = easeInQuad((p - 0.36) / 0.64)
                    let blemmiY = lerp(snap.startY, -0.18, upP)
                    let blemmiOffY = lerp(snap.startOffsetY, 0.0, upP)
                    let dangleTilt = sin(exitElapsed * 5.2 + Double(idx)) * 3.2
                    actors.append(StageActor(
                        id: snap.id,
                        sprite: .blemmiWatching,
                        x: snap.startX,
                        y: blemmiY,
                        offsetX: snap.startOffsetX,
                        offsetY: blemmiOffY,
                        scale: snap.startScale,
                        rotationDegrees: dangleTilt,
                        caption: (idx == 0 && upP < 0.5) ? "aloft." : nil,
                        zIndex: 2.0
                    ))
                    actors.append(StageActor(
                        id: "exit-angel-\(idx)",
                        sprite: flap,
                        x: snap.startX,
                        y: blemmiY,
                        offsetX: snap.startOffsetX,
                        offsetY: blemmiOffY + Self.angelGripOffsetY,
                        scale: 1.12,
                        zIndex: 4.0 + Double(idx) * 0.1
                    ))
                }
            }
        }
        stageActors = actors
    }

    // MARK: - Helpers & Deterministic PRNG

    private static func nextRandom(_ state: inout UInt64) -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state >> 16
    }

    private static func nextSwitchInterval(state: inout UInt64) -> Double {
        let span = maxActivitySwitchSeconds - minActivitySwitchSeconds
        let frac = Double(nextRandom(&state) % 1000) / 1000.0
        return minActivitySwitchSeconds + frac * span
    }

    private func warningLine(for reason: DistractionReason) -> String {
        switch reason {
        case .disallowedApp(let appName):
            if stepSeed % 2 == 0 {
                return "hrrm. \(appName.lowercased())?"
            }
            return AdmonitionLines.pick(from: CharacterID.blemmiWatching.quips, seed: stepSeed)
        case .disallowedSite(_, let domain):
            if stepSeed % 2 == 0 {
                return "oi. \(domain)?"
            }
            return AdmonitionLines.pick(from: CharacterID.blemmiWatching.quips, seed: stepSeed)
        case .unknownSiteInBrowser:
            return "hrrm. nope."
        }
    }

    private func scenarioOpeningLine(for scenario: BlockingScenario) -> String {
        switch scenario {
        case .candlelight: return "dark now."
        case .borderCreep: return "marginalia."
        case .cursorCreep: return "peek."
        case .pyramid: return "hup. stack."
        }
    }

    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * max(0.0, min(1.0, t))
    }

    private func easeOutCubic(_ t: Double) -> Double {
        let clamped = max(0.0, min(1.0, t))
        return 1.0 - pow(1.0 - clamped, 3.0)
    }

    private func easeInQuad(_ t: Double) -> Double {
        let clamped = max(0.0, min(1.0, t))
        return clamped * clamped
    }

    private func easeInOutQuad(_ t: Double) -> Double {
        let clamped = max(0.0, min(1.0, t))
        return clamped < 0.5 ? 2.0 * clamped * clamped : 1.0 - pow(-2.0 * clamped + 2.0, 2.0) / 2.0
    }
}
