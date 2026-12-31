import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm seated Blemmi hangs out in the corner doing slow, laconic hand-drawn cel activities.
    case calm = 0
    /// 1-3s off-task. Blemmi stands up frame-by-frame through the 8-cel stand-up sequence.
    case warning = 1
    /// 4-10s off-task. Screen dims gently and the active blocking tactic begins smoothly.
    case admonition = 2
    /// 11-20s off-task. Blocking tactic expands (more candles or larger screen-covering stacks).
    case multiplying = 3
    /// 21s+ off-task. Full cozy twilight / screen-covering candles or stack.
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
    case pyramid

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .candlelight: return "Candlelight"
        case .pyramid: return "Growing Stack"
        }
    }

    public var summary: String {
        switch self {
        case .candlelight:
            return "Dims screen while corner Blemmi stays sitting & reading, sending out candle flames in quick succession."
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
    /// Opacity for gentle fade-in / candle fade-out on exit.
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
    let caption: String?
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

/// Deterministic 30 Hz physics + crisp zero-fade cel Hub-Pose Transition Graph state machine:
/// - Drawn cel loops & masked-prop strips through canonical `.seatedRest` / `.standingIdle` hub poses
/// - Drawn 8-cel stand-up / sit-down sequence with zero size pop and zero crossfades
/// - Silent interactive click reactions (`lookUpConcerned`, `shakeClub`) with no speech bubble on click
/// - 2 configurable blocking tactics: Candlelight and Growing Stack
/// - 2 configurable smooth 30 Hz exits: Cartwheel off and Angel carry
public struct EscalationEngine: Equatable, Sendable {
    public static let maxPokeActors = 8
    /// Smooth 30 Hz simulation step (33.3ms) for buttery stage motion.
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

    /// Hub-Pose Transition Graph driving crisp cel corner loops, bridges, and silent click reactions.
    public private(set) var poseGraph = PoseGraphPlayer(initialNode: .reading)

    /// Corner Blemmi stand-up state (`0.0` = compact seated, `1.0` = uncrouched standing taller/bigger).
    public private(set) var cornerStandProgress: Double = 0.0
    public private(set) var cornerScale: Double = 0.82
    public private(set) var cornerScaleX: Double = 1.0
    public private(set) var cornerScaleY: Double = 1.0

    /// Live normalized screen coordinates of the corner Blemmi (updated by OverlayCoordinator, defaults bottom-right).
    public var cornerOriginX: Double = 0.90
    public var cornerOriginY: Double = 0.84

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
    private var rngState: UInt64 = 0x5EED_B1E3_2100
    private var activityElapsed: Double = 0.0
    private var currentActivityLimitSeconds: Double = 420.0
    private var warningAnimElapsed: Double = 0.0
    private var scenarioElapsed: Double = 0.0
    private var exitElapsed: Double = 0.0
    private var exitSnapshots: [ExitSnapshotActor] = []
    private var pokeWalkers: [PokeWalker] = []
    private var recoveryMessageSecondsRemaining: Int = 0

    public init(seed: UInt64? = nil) {
        if let seed {
            self.rngState = seed == 0 ? 1 : seed
        } else {
            self.rngState = UInt64.random(in: 1...UInt64.max)
        }
        self.currentActivityLimitSeconds = Self.nextSwitchInterval(state: &self.rngState)
    }

    /// Current crisp cel clip frame for the corner companion (or `nil` during alert standing poses).
    public var cornerClipFrame: AnimationFrame? {
        poseGraph.currentFrame
    }

    /// True while an exit choreography (smooth cartwheel or angel carry) is playing out.
    public var isExiting: Bool {
        activeExit != nil
    }

    /// True whenever the full-screen stage overlay has actors to display.
    public var hasStageVisuals: Bool {
        !stageActors.isEmpty
    }

    /// Effective screen dimming opacity (Candlelight deepens to near-opaque cloister night so it truly blocks the screen).
    public var effectiveDimOpacity: Double {
        if activeExit != nil {
            let fade = max(0.0, 1.0 - (exitElapsed / Self.exitDurationSeconds))
            let base = activeScenario == .candlelight ? 0.96 : tier.dimOpacity
            return base * fade
        }
        guard tier >= .admonition else { return tier.dimOpacity }
        if activeScenario == .candlelight {
            let quickRamp = easeInOutQuad(min(1.0, scenarioElapsed / 2.6))
            let deepRamp = easeInOutQuad(min(1.0, max(0.0, (scenarioElapsed - 2.6) / 4.0)))
            return lerp(0.42, 0.88, quickRamp) + lerp(0.0, 0.08, deepRamp)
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
                }
            } else if recoveryMessageSecondsRemaining > 0 {
                recoveryMessageSecondsRemaining -= 1
                if recoveryMessageSecondsRemaining == 0 {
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
                pokeWalkers.removeAll()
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
                    } else {
                        cornerMessage = AdmonitionLines.pick(from: CharacterID.blemmiCharging.quips, seed: stepSeed)
                    }
                }
            case .siege:
                if previousTier < .siege || distractedStreakSeconds % 7 == 0 {
                    if activeScenario == .candlelight {
                        cornerMessage = "cozy."
                    } else {
                        cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.siegeLines, seed: stepSeed)
                    }
                }
            }

            syncPoseGraphTarget()
            updateCornerPosture()
            rebuildStageActors()
            return newTier > previousTier
        }
    }

    /// Advances smooth 30 Hz stage physics, Hub-Pose cel graph, and dismissal exits.
    public mutating func stepAnimation(dt: Double = EscalationEngine.smoothStepSeconds) {
        // Sync target pose node and step cel Hub-Pose Graph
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
            rebuildStageActors()
        } else if !pokeWalkers.isEmpty {
            rebuildStageActors()
        }
        updateCornerPosture()
    }

    /// Silent, context-aware click handler for clicking corner Blemmi.
    /// Never shows a speech bubble on click, and never snuffs candles during Candlelight.
    @discardableResult
    public mutating func handleCornerClick() -> ClickReactionKind {
        stepSeed += 5

        let chosen: ClickReactionKind
        if tier >= .admonition && activeScenario == .candlelight {
            // Do NOT snuff candles when sending out flames; simply glance up silently
            chosen = .lookUpConcerned
        } else if tier >= .warning {
            chosen = .shakeClub
            _ = pokeFigure(silent: true)
        } else if currentSeatedActivity == .clubSwing {
            chosen = .shakeClub
        } else {
            chosen = .lookUpConcerned
        }

        triggerClickReaction(chosen)
        return chosen
    }

    /// Triggers a specific silent click reaction directly in the Hub-Pose Transition Graph (zero speech text).
    public mutating func triggerClickReaction(_ reaction: ClickReactionKind) {
        stepSeed += 3
        poseGraph.triggerReaction(reaction)
        updateCornerPosture()
    }

    /// Clicking/poking corner Blemmi during stacks dispatches a real Blemmi that bounds in from a screen edge.
    @discardableResult
    public mutating func pokeFigure(silent: Bool = false) -> StageActor? {
        guard tier >= .warning else { return nil }
        guard pokeWalkers.count < Self.maxPokeActors else {
            if !silent {
                cornerMessage = "full."
            }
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
            caption: silent ? nil : AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed)
        )
        pokeWalkers.append(walker)
        if !silent {
            cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed + 1)
        }
        updateCornerPosture()
        rebuildStageActors()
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
        cornerScale = 0.82
        cornerScaleX = 1.0
        cornerScaleY = 1.0
        activityElapsed = 0
        nextSeatedActivity = nil
        warningAnimElapsed = 0
        cornerCharacter = currentSeatedActivity.sampleSprite(atTime: 0)
        cornerMessage = nil
        activeReason = nil
        activeExit = nil
        scenarioElapsed = 0
        exitElapsed = 0
        exitSnapshots.removeAll()
        stageActors.removeAll()
        pokeWalkers.removeAll()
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
        tier >= .admonition && activeScenario == .candlelight
    }

    private mutating func syncPoseGraphTarget() {
        if staysSeatedForActiveTactic {
            // Stays calmly sitting & reading while candle flames cover the screen
            poseGraph.setDesiredNode(.reading)
            return
        }

        switch tier {
        case .calm:
            poseGraph.setDesiredNode(PoseNode(activity: currentSeatedActivity))
        case .warning:
            // Smoothly alternates standing guard <-> pointing using the 5-cel hand-drawn bridge!
            let cycle = warningAnimElapsed.truncatingRemainder(dividingBy: 4.8)
            poseGraph.setDesiredNode(cycle >= 2.2 ? .standingPointing : .standingIdle)
        case .admonition:
            poseGraph.setDesiredNode(.standingPointing)
        case .multiplying, .siege:
            // Smoothly cycles watching <-> pointing <-> alert using hand-drawn bridges!
            let phase = Int(warningAnimElapsed / 2.4) % 3
            switch phase {
            case 0: poseGraph.setDesiredNode(.standingPointing)
            case 1: poseGraph.setDesiredNode(.standingAlert)
            default: poseGraph.setDesiredNode(.standingIdle)
            }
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
        // Because `clip_bridge_rest_stand` bakes exact constant torso volume from seated (356/512)
        // to stout standing (438/512) directly into its 8 footline-locked cels, standing scale `1.13`
        // matches seated scale `0.90` at frame 0 within 0.2pt with zero double-scaling or pop.
        let isStandingClip: Bool
        if let seg = poseGraph.activeSegment {
            isStandingClip = seg.clip == .bridgeRestToStand || seg.clip == .bridgeWatchToPoint || seg.clip == .bridgeWatchToAlert
        } else {
            isStandingClip = poseGraph.currentNode.isStanding
        }
        cornerScale = isStandingClip ? 1.22 : 0.82
        cornerScaleX = 1.0
        cornerScaleY = 1.0

        // Keep fallback CharacterID synced with the active PoseGraph node / clip
        if let seg = poseGraph.activeSegment {
            switch seg.clip {
            case .reactConcerned:
                cornerCharacter = .blemmiConcernedUp
            case .reactShakeClub:
                cornerCharacter = (Int(poseGraph.segmentElapsed * 10.0) % 2 == 0) ? .blemmiShakeClub1 : .blemmiShakeClub2
            case .bridgeRestToStand:
                let standSprites: [CharacterID] = [
                    .blemmiSeatedRest, .blemmiStand1, .blemmiStand2, .blemmiStand2b,
                    .blemmiStand3b, .blemmiStand4, .blemmiStand5, .blemmiWatching
                ]
                let idx = poseGraph.currentFrame?.frameIndex ?? 0
                cornerCharacter = standSprites[max(0, min(standSprites.count - 1, idx))]
            case .bridgeWatchToPoint:
                let pointSprites: [CharacterID] = [
                    .blemmiWatching, .blemmiPointT1, .blemmiPointT2, .blemmiPointing
                ]
                let idx = poseGraph.currentFrame?.frameIndex ?? 0
                cornerCharacter = pointSprites[max(0, min(pointSprites.count - 1, idx))]
            case .bridgeWatchToAlert:
                let alertSprites: [CharacterID] = [.blemmiWatching, .blemmiAlertMid, .blemmiCharging]
                let idx = poseGraph.currentFrame?.frameIndex ?? 0
                cornerCharacter = alertSprites[max(0, min(alertSprites.count - 1, idx))]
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
            cornerCharacter = .blemmiWatching
        case .standingPointing:
            cornerCharacter = .blemmiPointing
        case .standingAlert:
            cornerCharacter = .blemmiCharging
        }
    }

    // MARK: - Blocking Tactics (Zero Pop-Ins, Smooth 30 Hz Motion)

    private mutating func rebuildStageActors() {
        var actors: [StageActor] = []

        if tier >= .admonition, let activeScenario {
            switch activeScenario {
            case .candlelight:
                actors = buildCandlelightActors(t: scenarioElapsed)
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
    /// across the darkened screen, filling the entire viewport with a dense sea of large flickering candles.
    private func buildCandlelightActors(t: Double) -> [StageActor] {
        let candleSlots: [(x: Double, y: Double, scale: Double)] = [
            // Wave 1: immediate center-screen blackout blanket
            (0.50, 0.50, 1.48), (0.62, 0.56, 1.42), (0.38, 0.54, 1.44),
            (0.54, 0.38, 1.38), (0.42, 0.40, 1.40), (0.68, 0.44, 1.36),
            (0.30, 0.46, 1.38), (0.58, 0.68, 1.46), (0.44, 0.68, 1.46),
            (0.72, 0.66, 1.42), (0.28, 0.64, 1.44), (0.50, 0.26, 1.32),
            // Wave 2: dense staggered fill across mid-screen and edges
            (0.64, 0.28, 1.30), (0.36, 0.28, 1.32), (0.78, 0.36, 1.34),
            (0.20, 0.36, 1.34), (0.82, 0.54, 1.38), (0.16, 0.54, 1.40),
            (0.84, 0.72, 1.42), (0.16, 0.72, 1.44), (0.66, 0.80, 1.48),
            (0.52, 0.82, 1.50), (0.36, 0.82, 1.48), (0.22, 0.82, 1.46),
            (0.76, 0.20, 1.26), (0.58, 0.16, 1.26), (0.42, 0.16, 1.26),
            (0.24, 0.20, 1.26),
            // Wave 3: full-viewport wall-to-wall overlapping sea of candles
            (0.90, 0.24, 1.28), (0.10, 0.24, 1.28), (0.92, 0.44, 1.34),
            (0.08, 0.44, 1.34), (0.92, 0.64, 1.38), (0.08, 0.64, 1.40),
            (0.08, 0.84, 1.44), (0.88, 0.12, 1.22), (0.70, 0.10, 1.22),
            (0.50, 0.10, 1.24), (0.32, 0.10, 1.22), (0.14, 0.12, 1.22),
            (0.46, 0.46, 1.44), (0.58, 0.46, 1.42), (0.34, 0.48, 1.42),
            (0.74, 0.52, 1.40), (0.24, 0.52, 1.42), (0.48, 0.62, 1.48),
            (0.64, 0.64, 1.46), (0.34, 0.66, 1.46), (0.78, 0.78, 1.48),
            (0.44, 0.76, 1.50), (0.60, 0.76, 1.50), (0.28, 0.76, 1.48),
            (0.56, 0.30, 1.34), (0.44, 0.30, 1.34), (0.70, 0.34, 1.34),
            (0.28, 0.34, 1.34)
        ]

        let candleSprites: [CharacterID] = [.candle1, .candle2, .candle3]
        let cadence = 0.22
        let floatDuration = 0.66
        let startX = cornerOriginX
        let startY = cornerOriginY

        let launchedTotal = min(candleSlots.count, Int(t / cadence) + 1)

        var result: [StageActor] = []
        for idx in 0..<launchedTotal {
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
                let orbPhase = rawP < 0.45 ? 1.0 : max(0.0, 1.0 - (rawP - 0.45) / 0.55)
                let curScale = lerp(0.28, slot.scale, easeOutCubic(rawP))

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
                    opacity: min(1.0, age / 0.10)
                ))
            } else {
                result.append(StageActor(
                    id: "candle-\(idx)",
                    sprite: candleSprites[flameIdx],
                    x: slot.x,
                    y: slot.y,
                    scale: slot.scale,
                    isFlipped: idx % 2 == 1,
                    zIndex: 1.5 + slot.y * 2.0 + Double(idx) * 0.001,
                    hasCandleGlow: true,
                    orbPhase: 0.0,
                    opacity: 1.0
                ))
            }
        }

        return result
    }

    /// Blocking Tactic 2 (Growing Stack):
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
