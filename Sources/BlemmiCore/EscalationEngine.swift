import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm seated Blemmi hangs out in the corner doing slow, laconic activities.
    case calm = 0
    /// 1-3s off-task. Blemmi smoothly uncrouches and stands taller to warn you.
    case warning = 1
    /// 4-10s off-task. Screen dims gently; Blemmis physically enter and begin the active blocking tactic.
    case admonition = 2
    /// 11-20s off-task. Blocking tactic expands (more candles, larger stacks, marching patrol).
    case multiplying = 3
    /// 21s+ off-task. Full cozy twilight / screen-covering stack.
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
    case angelDrop

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .candlelight: return "Candlelight"
        case .pyramid: return "Growing Stack"
        case .angelDrop: return "Blemmi March"
        }
    }

    public var summary: String {
        switch self {
        case .candlelight: return "Dims screen, lights floating palm-orb candles, stands up, and keeps conjuring."
        case .pyramid: return "Blemmis march in, jump smoothly, and keep stacking into bigger shapes until screen is covered."
        case .angelDrop: return "Angels lower Blemmis from above who then march smoothly across the bottom of the screen."
        }
    }
}

/// Dismissal choreography played when the user returns to work or closes the distracting window.
/// Randomly switches between smooth Angel carry and smooth Cartwheel.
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
    /// When true (conjured candles / orbs), renders a warm golden radial candlelight glow behind the sprite.
    public var hasCandleGlow: Bool
    /// `0.0` = solid sprite; `1.0` = pure glowing golden candlelight orb floating out of Blemmi's palm,
    /// smoothly decreasing `1.0 -> 0.0` as the orb expands into a full flickering beeswax candle.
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

/// Deterministic, 30 Hz smooth animation & physics state machine:
/// - Smooth 5-frame reading with page settle, slow laconic activities switching randomly every ~10 min
/// - Seamless stand-up & scale-up uncrouching when warning/scolding
/// - Stateful physical entries (marching in from edges or carried down by Angels — zero pop-ins)
/// - Smooth palm-orb-to-candle expansion + stand-up during Candlelight Reading
/// - Smooth marching + squash-and-stretch jumping into ever-growing screen-covering stacks
/// - Smooth 30 Hz proportion-preserving cartwheel & Angel carry exits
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
    /// Duration of the intermediate put-down -> seated_rest -> pick-up prop transition.
    public static let propTransitionDurationSeconds = 1.8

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

    /// Corner Blemmi stand-up state (`0.0` = compact seated, `1.0` = uncrouched standing taller/bigger).
    public private(set) var cornerStandProgress: Double = 0.0
    public private(set) var cornerScale: Double = 0.88
    public private(set) var cornerScaleX: Double = 1.0
    public private(set) var cornerScaleY: Double = 1.0

    public private(set) var currentSeatedActivity: SeatedActivity = .reading
    public private(set) var nextSeatedActivity: SeatedActivity? = nil
    public private(set) var activeScenario: BlockingScenario = .candlelight
    public private(set) var activeExit: ExitChoreography? = nil
    public private(set) var stageActors: [StageActor] = []

    /// Optional forced scenario / exit for previewing a specific routine.
    public var preferredScenario: BlockingScenario? = nil
    public var preferredExit: ExitChoreography? = nil

    private var stepSeed: Int = 0
    private var rngState: UInt64 = 0x5EED_B1E3_1500
    private var activityElapsed: Double = 0.0
    private var currentActivityLimitSeconds: Double = 600.0
    private var transitionElapsed: Double? = nil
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

    /// True while an exit choreography (smooth cartwheel or angel carry) is playing out.
    public var isExiting: Bool {
        activeExit != nil
    }

    /// Effective screen dimming opacity (Candlelight dims deeper smoothly as Blemmi lights candles).
    public var effectiveDimOpacity: Double {
        if activeExit != nil {
            let fade = max(0.0, 1.0 - (exitElapsed / Self.exitDurationSeconds))
            let base = activeScenario == .candlelight ? 0.64 : tier.dimOpacity
            return base * fade
        }
        guard tier >= .admonition else { return tier.dimOpacity }
        if activeScenario == .candlelight {
            let ramp = easeInOutQuad(min(1.0, scenarioElapsed / 2.4))
            return lerp(0.18, 0.64, ramp)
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
                activeScenario = preferredScenario ?? Self.scenarioForEpisode(totalDistractionEpisodes)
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
                    cornerMessage = scenarioOpeningLine(for: activeScenario)
                }
            case .multiplying:
                if previousTier < .multiplying {
                    cornerMessage = activeScenario == .candlelight
                        ? "more light."
                        : AdmonitionLines.pick(from: CharacterID.blemmiCharging.quips, seed: stepSeed)
                }
            case .siege:
                if previousTier < .siege || distractedStreakSeconds % 7 == 0 {
                    cornerMessage = activeScenario == .candlelight
                        ? "cozy."
                        : AdmonitionLines.pick(from: AdmonitionLines.siegeLines, seed: stepSeed)
                }
            }

            updateCornerPosture()
            rebuildStageActors()
            return newTier > previousTier
        }
    }

    /// Advances smooth 30 Hz physics, stand-up uncrouching, marching, jumping, palm-orb expansion & exits.
    public mutating func stepAnimation(dt: Double = EscalationEngine.smoothStepSeconds) {
        // 1. Smoothly animate corner Blemmi standing up (growing taller) or crouching back down
        let targetStand: Double = (tier >= .warning) ? 1.0 : 0.0
        let standSpeed: Double = (targetStand > cornerStandProgress) ? (1.0 / 0.55) : (1.0 / 0.65)
        if cornerStandProgress < targetStand {
            cornerStandProgress = min(targetStand, cornerStandProgress + dt * standSpeed)
        } else if cornerStandProgress > targetStand {
            cornerStandProgress = max(targetStand, cornerStandProgress - dt * standSpeed)
        }

        // Advance any marching poked Blemmis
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
            if tier == .calm && cornerStandProgress <= 0.01 {
                advanceCalmActivityClock(dt: dt)
            }
            updateCornerPosture()
            return
        }

        if tier == .calm {
            if cornerStandProgress <= 0.01 {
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

    /// Clicking/poking corner Blemmi dispatches a real Blemmi that physically marches in from a screen edge!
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
        cornerStandProgress = 0.0
        cornerScale = 0.88
        cornerScaleX = 1.0
        cornerScaleY = 1.0
        activityElapsed = 0
        transitionElapsed = nil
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

    // MARK: - Corner Seamless Stand-Up / Crouch & ~10-Min Core Activity Scheduler

    private mutating func advanceCalmActivityClock(dt: Double) {
        if let tr = transitionElapsed {
            let nextTr = tr + dt
            if nextTr >= Self.propTransitionDurationSeconds {
                if let target = nextSeatedActivity {
                    currentSeatedActivity = target
                }
                nextSeatedActivity = nil
                transitionElapsed = nil
                activityElapsed = 0
                currentActivityLimitSeconds = Self.nextSwitchInterval(state: &rngState)
            } else {
                transitionElapsed = nextTr
            }
            return
        }

        activityElapsed += dt
        if activityElapsed >= currentActivityLimitSeconds {
            let others = SeatedActivity.allCases.filter { $0 != currentSeatedActivity }
            let idx = Int(Self.nextRandom(&rngState) % UInt64(others.count))
            nextSeatedActivity = others[idx]
            transitionElapsed = 0.0
        }
    }

    private mutating func updateCornerPosture() {
        let p = easeInOutQuad(cornerStandProgress)
        // Smoothly grow bigger/taller when uncrouching (0.88 seated -> 1.16 standing!)
        cornerScale = lerp(0.88, 1.16, p)

        if cornerStandProgress <= 0.01 {
            cornerScaleX = 1.0
            cornerScaleY = 1.0
            if let tr = transitionElapsed, let next = nextSeatedActivity {
                if tr < 0.55 {
                    cornerCharacter = currentSeatedActivity.reachSprite
                } else if tr < 1.25 {
                    cornerCharacter = .blemmiSeatedRest
                } else {
                    cornerCharacter = next.reachSprite
                }
            } else {
                cornerCharacter = currentSeatedActivity.sampleSprite(atTime: activityElapsed)
            }
            return
        }

        if cornerStandProgress < 0.99 {
            // Mid-transition crouch <-> stand with subtle organic squash/stretch
            let rising = (tier >= .warning)
            if cornerStandProgress < 0.28 {
                cornerCharacter = .blemmiSeatedRest
                cornerScaleX = 1.05
                cornerScaleY = 0.94
            } else if cornerStandProgress < 0.72 {
                cornerCharacter = .blemmiBrace
                let riseMid = (cornerStandProgress - 0.28) / 0.44
                cornerScaleX = lerp(1.06, 0.96, rising ? riseMid : (1.0 - riseMid))
                cornerScaleY = lerp(0.92, 1.05, rising ? riseMid : (1.0 - riseMid))
            } else {
                cornerCharacter = rising ? .blemmiWatching : .blemmiDone
                cornerScaleX = 1.0
                cornerScaleY = 1.0
            }
            return
        }

        // Fully uncrouched & standing tall
        cornerScaleX = 1.0
        cornerScaleY = 1.0
        switch tier {
        case .calm:
            cornerCharacter = .blemmiDone
        case .warning:
            let cycle = warningAnimElapsed.truncatingRemainder(dividingBy: 2.2)
            cornerCharacter = cycle > 1.55 ? .blemmiPointing : .blemmiWatching
        case .admonition:
            cornerCharacter = activeScenario == .candlelight ? .blemmiTorch : .blemmiPointing
        case .multiplying, .siege:
            let beat = Int(warningAnimElapsed * 1.4) % 3
            if activeScenario == .candlelight {
                cornerCharacter = beat == 0 ? .blemmiTorch : .blemmiWatching
            } else {
                cornerCharacter = beat == 0 ? .blemmiCharging : (beat == 1 ? .blemmiPointing : .blemmiWatching)
            }
        }
    }

    // MARK: - Blocking Tactics (Zero Pop-Ins, Smooth 30 Hz Motion)

    private mutating func rebuildStageActors() {
        var actors: [StageActor] = []

        if tier >= .admonition {
            switch activeScenario {
            case .candlelight:
                actors = buildCandlelightActors(t: scenarioElapsed)
            case .pyramid:
                actors = buildGrowingStackActors(t: scenarioElapsed)
            case .angelDrop:
                actors = buildAngelMarchActors(t: scenarioElapsed)
            }
        }

        // Render poked Blemmis physically marching in from off-screen edges
        for (idx, walker) in pokeWalkers.enumerated() {
            let walkDur = 1.25
            let rawP = min(1.0, walker.elapsed / walkDur)
            let startX = walker.fromLeft ? -0.08 : 1.08
            let curX = lerp(startX, walker.targetX, easeOutCubic(rawP))
            if rawP < 1.0 {
                let m = marchFrame(phase: walker.elapsed * 5.2 + Double(idx), facingRight: walker.fromLeft)
                actors.append(StageActor(
                    id: walker.id,
                    sprite: m.sprite,
                    x: curX,
                    y: walker.targetY,
                    offsetY: m.bobY,
                    scale: 1.05,
                    scaleX: m.scaleX,
                    scaleY: m.scaleY,
                    rotationDegrees: m.leanDeg,
                    isFlipped: m.flipped,
                    caption: rawP > 0.3 ? walker.caption : nil,
                    zIndex: 8.0 + Double(idx) * 0.1
                ))
            } else {
                let sway = sin((walker.elapsed - walkDur) * 2.2 + Double(idx)) * 2.5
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
    /// 1. Blemmi physically marches in from the right edge (no pop-in!) and sits down as screen dims.
    /// 2. Lights first candles: golden candlelight orb spawns right in its raised palm, smoothly floats out
    ///    in an arc, and expands smoothly into a full glowing flickering beeswax candle!
    /// 3. Smoothly stands up taller & bigger (`scale 0.90 -> 1.16`), continuing to conjure floating palm-orb candles
    ///    across the dimmed screen!
    private func buildCandlelightActors(t: Double) -> [StageActor] {
        var result: [StageActor] = []
        let centerX = 0.50
        let centerY = 0.58

        // Destinations for conjured candles around the dimmed window
        let candleSlots: [(dx: Double, dy: Double, scale: Double)] = [
            (0, -108, 0.78),      // Center candle right above/in front of window!
            (-136, 12, 0.74),
            (138, 14, 0.74),
            (-225, 42, 0.76),
            (228, 40, 0.76),
            (-96, -54, 0.68),
            (98, -52, 0.68),
            (-300, 8, 0.74),
            (302, 10, 0.74),
            (-182, -74, 0.68),
            (184, -72, 0.68),
            (-262, -46, 0.70),
            (264, -44, 0.70),
            (-360, 44, 0.74),
            (362, 42, 0.74),
            (0, -190, 0.70)
        ]

        // Timeline:
        // 0.00 - 1.10s: Blemmi marches smoothly in from off-screen right (x = 1.06 -> 0.50)
        // 1.10 - 1.65s: Blemmi smoothly crouches down into seated posture (1.12 -> 0.90)
        // 1.65 - 3.65s: Seated Blemmi lights the centerpiece candle (golden orb floats from palm -> expands into candle!)
        // 3.65 - 4.40s: Blemmi smoothly stands up & grows bigger (0.90 -> 1.16)!
        // 4.40s+      : Standing Blemmi calmly conjures more floating palm-orb candles over & over!
        let marchEnd = 1.10
        let sitEnd = 1.65
        let standStart = 3.65
        let standEnd = 4.40

        // Schedule candle launches: #0 launches at t=2.10 (while seated!), then every 1.9s from t=4.60 onward
        var launchTimes: [Double] = [2.10]
        for idx in 1..<candleSlots.count {
            launchTimes.append(4.60 + Double(idx - 1) * 1.90)
        }

        // Determine if Blemmi is currently raising its palm to launch a candle orb
        let activeLaunchIdx = launchTimes.firstIndex { t >= ($0 - 0.55) && t < ($0 + 0.35) }

        // Render Blemmi according to its physical continuous state
        let bSprite: CharacterID
        let bX: Double
        let bOffX: Double
        let bOffY: Double
        let bScale: Double
        let bScaleX: Double
        let bScaleY: Double
        let bRot: Double
        let bFlipped: Bool
        var bCaption: String? = nil

        if t < marchEnd {
            let p = easeOutCubic(t / marchEnd)
            let m = marchFrame(phase: t * 5.2, facingRight: false)
            bSprite = m.sprite
            bX = lerp(1.06, centerX, p)
            bOffX = 0
            bOffY = m.bobY
            bScale = 1.10
            bScaleX = m.scaleX
            bScaleY = m.scaleY
            bRot = m.leanDeg
            bFlipped = m.flipped
            bCaption = p > 0.4 ? "too bright." : nil
        } else if t < sitEnd {
            let p = easeInOutQuad((t - marchEnd) / (sitEnd - marchEnd))
            bX = centerX
            bOffX = 0
            bOffY = lerp(0.0, 18.0, p)
            bScale = lerp(1.10, 0.92, p)
            bScaleX = lerp(1.0, 1.04, sin(p * .pi))
            bScaleY = lerp(1.0, 0.93, sin(p * .pi))
            bRot = 0
            bFlipped = false
            bSprite = p < 0.55 ? .blemmiBrace : .blemmiSeatedRest
        } else if t < standStart {
            // Seated & lighting the first candle from its palm!
            bX = centerX
            bOffX = 0
            bOffY = 18.0
            bScale = 0.92
            bScaleX = 1.0
            bScaleY = 1.0
            bRot = 0
            bFlipped = false
            if let li = activeLaunchIdx {
                let lt = t - (launchTimes[li] - 0.55)
                bSprite = lt < 0.35 ? .blemmiConjure1 : .blemmiConjure2
                bCaption = lt > 0.25 ? "light." : nil
            } else {
                bSprite = SeatedActivity.reading.sampleSprite(atTime: t - sitEnd)
            }
        } else if t < standEnd {
            // Smoothly standing up and growing bigger after lighting the first candle!
            let p = easeInOutQuad((t - standStart) / (standEnd - standStart))
            bX = centerX
            bOffX = 0
            bOffY = lerp(18.0, 0.0, p)
            bScale = lerp(0.92, 1.16, p)
            bScaleX = lerp(1.05, 0.96, sin(p * .pi))
            bScaleY = lerp(0.94, 1.06, sin(p * .pi))
            bRot = 0
            bFlipped = false
            if p < 0.25 {
                bSprite = .blemmiSeatedRest
            } else if p < 0.72 {
                bSprite = .blemmiBrace
            } else {
                bSprite = .blemmiTorch
            }
            bCaption = p > 0.5 ? "hup." : nil
        } else {
            // Standing tall in the dimmed candlelight, laconically conjuring more candles!
            bX = centerX
            bOffX = 0
            bOffY = 0
            bScale = 1.16
            bScaleX = 1.0
            bScaleY = 1.0
            bRot = sin((t - standEnd) * 1.4) * 1.5
            bFlipped = false
            if let li = activeLaunchIdx {
                let lt = t - (launchTimes[li] - 0.55)
                bSprite = lt < 0.35 ? .blemmiTorch : .blemmiPointing
                bCaption = (li % 3 == 0) ? "poof." : nil
            } else {
                bSprite = (Int((t - standEnd) * 0.5) % 2 == 0) ? .blemmiTorch : .blemmiWatching
            }
        }

        // Exact raised palm offset where the candlelight orb originates
        let palmOffX = (t < standStart) ? 46.0 : 48.0
        let palmOffY = (t < standStart) ? -8.0 : -34.0

        // Render all launched candlelight orbs & expanded flickering candles
        let candleSprites: [CharacterID] = [.candle1, .candle2, .candle3]
        let floatDuration = 1.15
        for idx in 0..<candleSlots.count {
            let launchAt = launchTimes[idx]
            guard t >= launchAt else { continue }
            let slot = candleSlots[idx]
            let age = t - launchAt
            let flameIdx = Int(t * 4.5 + Double(idx) * 1.7) % candleSprites.count

            if age < floatDuration {
                // Smooth curved float from Blemmi's raised palm -> expanding smoothly from glowing orb into full candle!
                let rawP = age / floatDuration
                let p = easeInOutQuad(rawP)
                let curOffX = lerp(palmOffX, slot.dx, p)
                let arcLift = sin(rawP * .pi) * 48.0
                let curOffY = lerp(palmOffY, slot.dy, p) - arcLift
                // First 55%: pure glowing golden candlelight orb; 55%..100%: smoothly expands into full candle!
                let orbPhase = rawP < 0.55 ? 1.0 : max(0.0, 1.0 - (rawP - 0.55) / 0.45)
                let curScale = lerp(0.24, slot.scale, easeOutCubic(rawP))

                result.append(StageActor(
                    id: "candle-\(idx)",
                    sprite: candleSprites[flameIdx],
                    x: centerX,
                    y: centerY,
                    offsetX: curOffX,
                    offsetY: curOffY,
                    scale: curScale,
                    isFlipped: idx % 2 == 1,
                    zIndex: 5.5,
                    hasCandleGlow: true,
                    orbPhase: orbPhase,
                    opacity: min(1.0, age / 0.15)
                ))
            } else {
                // Settled flickering medieval beeswax candle
                result.append(StageActor(
                    id: "candle-\(idx)",
                    sprite: candleSprites[flameIdx],
                    x: centerX,
                    y: centerY,
                    offsetX: slot.dx,
                    offsetY: slot.dy,
                    scale: slot.scale,
                    isFlipped: idx % 2 == 1,
                    zIndex: slot.dy < 0 ? 1.5 : 4.5,
                    hasCandleGlow: true,
                    orbPhase: 0.0,
                    opacity: 1.0
                ))
            }
        }

        result.append(StageActor(
            id: "candle-reader",
            sprite: bSprite,
            x: bX,
            y: centerY,
            offsetX: bOffX,
            offsetY: bOffY,
            scale: bScale,
            scaleX: bScaleX,
            scaleY: bScaleY,
            rotationDegrees: bRot,
            isFlipped: bFlipped,
            caption: bCaption,
            zIndex: 3.0
        ))

        return result
    }

    /// Blocking Tactic 2 (Growing Stack):
    /// Blemmis physically march in from left/right off-screen edges, perform a smooth crouch-launch jump
    /// with squash-and-stretch, and keep stacking into bigger and bigger tight shoulder-to-shoulder shapes
    /// (3-2-1 -> 5-4-3-2-1 -> 7-6-5-4-3 fortress wall = up to 28 Blemmis) until the screen is covered!
    private func buildGrowingStackActors(t: Double) -> [StageActor] {
        struct StackSlot {
            let id: String
            let colUnits: Double // in multiples of pyramidColStepX
            let row: Int         // 0 = bottom, 1..4 = stacked upward
            let fromLeft: Bool
            let z: Double
        }

        // Progressive expansion order that never displaces already-placed Blemmis:
        // Wave 1 (6): 3-2-1 pyramid
        // Wave 2 (+9 = 15): expands to 5-4-3-2-1 pyramid
        // Wave 3 (+13 = 28): widens to 7-6-5-4-3 screen-covering wall!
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
        let spawnCadence = 0.95

        for (idx, item) in orderedGrid.enumerated() {
            let enterAt = Double(idx) * spawnCadence
            guard t >= enterAt else { break }

            let localT = t - enterAt
            let fromLeft = item.col < 0 || (item.col == 0 && idx % 2 == 0)
            let targetOffX = item.col * colStep
            let targetOffY = -Double(item.row) * rowStep

            // Phase 1: March in smoothly from off-screen edge to launch position
            let marchDur = 0.95
            // Phase 2: Crouch jump anticipation (only if jumping up a row or hopping into slot)
            let crouchDur = 0.22
            // Phase 3: Smooth parabolic jump with stretch & apex
            let jumpDur = 0.62 + Double(item.row) * 0.08
            // Phase 4: Soft landing settle squash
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

            if localT < marchDur {
                // Smooth marching entry from off-screen!
                let p = easeOutCubic(localT / marchDur)
                let m = marchFrame(phase: localT * 5.6 + Double(idx), facingRight: fromLeft)
                actorX = lerp(startEdgeX, launchX, p)
                actorOffX = lerp(0.0, launchOffX, p)
                actorOffY = m.bobY
                sprite = m.sprite
                sX = m.scaleX
                sY = m.scaleY
                rot = m.leanDeg
                flipped = m.flipped
            } else if localT < marchDur + crouchDur {
                // Deep smooth crouch anticipation before springing upward
                let cp = easeInOutQuad((localT - marchDur) / crouchDur)
                actorX = launchX
                actorOffX = launchOffX
                actorOffY = lerp(0.0, 10.0, cp)
                sprite = .blemmiBrace
                sX = lerp(1.0, 1.10, cp)
                sY = lerp(1.0, 0.84, cp)
                rot = 0
                flipped = !fromLeft
            } else if localT < marchDur + crouchDur + jumpDur {
                // Smooth parabolic leap up onto shoulders below!
                let rawP = (localT - marchDur - crouchDur) / jumpDur
                let p = easeInOutQuad(rawP)
                actorX = launchX
                actorOffX = lerp(launchOffX, targetOffX, p)
                let peakExtra = 85.0 + Double(item.row) * 24.0
                let arcLift = sin(rawP * .pi) * peakExtra
                actorOffY = lerp(10.0, targetOffY, p) - arcLift
                // Stretch at takeoff & landing, neat mid-air tuck at peak
                let takeoffStretch = sin(min(1.0, rawP * 2.5) * .pi)
                sX = lerp(1.0, 0.91, takeoffStretch)
                sY = lerp(1.0, 1.10, takeoffStretch)
                sprite = rawP < 0.7 ? .blemmiCharging : .blemmiBrace
                rot = (fromLeft ? 1.0 : -1.0) * sin(rawP * .pi) * 11.0
                flipped = !fromLeft
            } else if localT < marchDur + crouchDur + jumpDur + settleDur {
                // Soft shock-absorbing landing on shoulders
                let sp = (localT - marchDur - crouchDur - jumpDur) / settleDur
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
                // Settled tightly on shoulders! Top-most active Blemmi points/scolds, others brace!
                let settledT = localT - (marchDur + crouchDur + jumpDur + settleDur)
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

    /// Blocking Tactic 3 (Angel March):
    /// High Gothic Angels swoop smoothly down from off-screen top carrying Blemmis by the shoulders,
    /// set them down at the bottom of the screen, and each delivered Blemmi marches smoothly back and forth!
    private func buildAngelMarchActors(t: Double) -> [StageActor] {
        let dropEntries: [(dropX: Double, patrolMin: Double, patrolMax: Double, speed: Double)] = [
            (0.24, 0.10, 0.46, 0.11),
            (0.68, 0.48, 0.86, 0.10),
            (0.45, 0.16, 0.78, 0.12),
            (0.32, 0.12, 0.64, 0.095),
            (0.62, 0.34, 0.88, 0.115)
        ]

        let cycleDuration = 3.2
        var result: [StageActor] = []

        for (idx, entry) in dropEntries.enumerated() {
            let startAt = Double(idx) * cycleDuration
            guard t >= startAt else { break }
            let localT = t - startAt
            let dropY = 0.85
            let flap: CharacterID = (Int(localT * 4.8) % 2 == 0) ? .angelCarry1 : .angelCarry2
            let zBase = 2.0 + Double(idx) * 0.25

            if localT < 1.45 {
                // Smooth Angel descent gripping Blemmi by the shoulders
                let p = easeOutCubic(localT / 1.45)
                let blemmiY = lerp(-0.10, dropY, p)
                let sway = sin(localT * 4.2) * 2.5 * (1.0 - p)
                result.append(StageActor(
                    id: "am-angel-\(idx)",
                    sprite: flap,
                    x: entry.dropX,
                    y: blemmiY,
                    offsetY: Self.angelGripOffsetY,
                    scale: 1.12,
                    caption: (p > 0.35 && p < 0.82 && idx == 0) ? "down yon." : nil,
                    zIndex: zBase + 1.0
                ))
                result.append(StageActor(
                    id: "am-blemmi-\(idx)",
                    sprite: .blemmiWatching,
                    x: entry.dropX,
                    y: blemmiY,
                    scale: 1.05,
                    rotationDegrees: sway,
                    caption: (p > 0.5 && idx == 0) ? "hup." : nil,
                    zIndex: zBase
                ))
            } else {
                // Delivered! Smoothly marches back and forth across the bottom of the screen!
                let marchT = localT - 1.45
                let span = max(0.05, entry.patrolMax - entry.patrolMin)
                let halfPeriod = span / entry.speed
                let fullPeriod = halfPeriod * 2.0
                let initialOffset = (entry.dropX - entry.patrolMin) / entry.speed
                let posInCycle = (marchT + initialOffset).truncatingRemainder(dividingBy: fullPeriod)
                let goingRight = posInCycle < halfPeriod
                let frac = goingRight ? (posInCycle / halfPeriod) : (1.0 - (posInCycle - halfPeriod) / halfPeriod)
                let curX = entry.patrolMin + frac * span

                let m = marchFrame(phase: marchT * 5.2 + Double(idx) * 1.9, facingRight: goingRight)
                result.append(StageActor(
                    id: "am-blemmi-\(idx)",
                    sprite: m.sprite,
                    x: curX,
                    y: dropY,
                    offsetY: m.bobY,
                    scale: 1.05,
                    scaleX: m.scaleX,
                    scaleY: m.scaleY,
                    rotationDegrees: m.leanDeg,
                    isFlipped: m.flipped,
                    caption: (marchT < 1.2 && idx == 0) ? "march." : nil,
                    zIndex: zBase
                ))

                // Angel smoothly flies back up off the top edge
                if localT < 2.95 {
                    let upP = easeInQuad((localT - 1.45) / 1.50)
                    let angelY = lerp(dropY, -0.18, upP)
                    result.append(StageActor(
                        id: "am-angel-\(idx)",
                        sprite: flap,
                        x: entry.dropX,
                        y: angelY,
                        offsetY: Self.angelGripOffsetY * (1.0 - upP),
                        scale: 1.12,
                        zIndex: zBase + 1.0
                    ))
                }
            }
        }
        return result
    }

    /// Reusable smooth marching stride generator (rhythmic stride frames + step bob + squash/stretch + lean).
    private func marchFrame(
        phase: Double,
        facingRight: Bool
    ) -> (sprite: CharacterID, bobY: Double, scaleX: Double, scaleY: Double, leanDeg: Double, flipped: Bool) {
        let stepCycle = phase.truncatingRemainder(dividingBy: 4.0)
        let norm = stepCycle >= 0 ? stepCycle : stepCycle + 4.0
        let sprite: CharacterID
        switch Int(norm) {
        case 0: sprite = .blemmiCharging  // Left-right stride
        case 1: sprite = .blemmiWatching  // Upright passing stance
        case 2: sprite = .blemmiPointing  // Opposite forward stride
        default: sprite = .blemmiWatching // Upright passing stance
        }
        // Smooth sine step-bounce at twice stride frequency
        let stepWave = abs(sin(norm * .pi * 0.5))
        let bobY = -stepWave * 10.0
        let scaleX = 1.0 + (1.0 - stepWave) * 0.03 - stepWave * 0.02
        let scaleY = 1.0 - (1.0 - stepWave) * 0.03 + stepWave * 0.03
        let leanDeg = (facingRight ? 3.5 : -3.5) + sin(norm * .pi) * 2.2
        return (sprite, bobY, scaleX, scaleY, leanDeg, !facingRight)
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

        let chosen: ExitChoreography
        if let preferredExit {
            chosen = preferredExit
        } else {
            let all = ExitChoreography.allCases
            chosen = all[Int(Self.nextRandom(&rngState) % UInt64(all.count))]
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
            // Smooth 30 Hz proportion-preserving continuous rolling cartwheel off nearest screen edge!
            let travelP = easeInOutQuad(p)
            for (idx, snap) in blemmiSnaps.enumerated() {
                let targetX = snap.goRight ? 1.18 : -0.18
                let x = lerp(snap.startX, targetX, travelP)
                let offX = lerp(snap.startOffsetX, 0.0, travelP)
                let y = lerp(snap.startY, min(0.86, max(0.60, snap.startY)), travelP)
                // Smooth wheel-spoke bounce synced to continuous 720-degree roll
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
            // Smooth 30 Hz High Gothic Angels swoop down to shoulder contact and carry Blemmis off the top!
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
        case .angelDrop: return "march."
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
