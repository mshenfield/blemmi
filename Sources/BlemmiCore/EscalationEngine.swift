import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm Blemmi hangs out in the corner doing slow, laconic activities.
    case calm = 0
    /// 1-3s off-task. Blemmi grabs club & riveted shield and grumbles.
    case warning = 1
    /// 4-10s off-task. Screen dims gently; the active blocking tactic begins.
    case admonition = 2
    /// 11-20s off-task. Blocking tactic intensifies (more candles, full pyramid, more dropped Blemmis).
    case multiplying = 3
    /// 21s+ off-task. Full cozy twilight / crowded window.
    case siege = 4

    public static func < (lhs: EscalationTier, rhs: EscalationTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Base screen dimming opacity (0.0 = clear, up to 0.50 = twilight).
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
        case .pyramid: return "Pyramid"
        case .angelDrop: return "Angel Drop"
        }
    }

    public var summary: String {
        switch self {
        case .candlelight: return "Dims the screen and laconically conjures candles to read by."
        case .pyramid: return "Blemmis stack shoulder-to-shoulder into a tight pyramid over the window."
        case .angelDrop: return "Angel descends from the top to seat Blemmis along the bottom."
        }
    }
}

/// Dismissal choreography played when the user returns to work or closes the distracting window.
/// Randomly switches between Angel carry and Cartwheel.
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
    public var rotationDegrees: Double
    public var isFlipped: Bool
    public var caption: String?
    public var zIndex: Double
    /// When true (cartwheel exit), preserves exact 4 Hz stop-motion feel instead of smooth 16 Hz motion.
    public var isSnappyStopMotion: Bool
    /// When true (conjured candles), renders a warm golden radial candlelight glow behind the sprite.
    public var hasCandleGlow: Bool
    /// Optional opacity for gentle candle fade-in / snuff-out.
    public var opacity: Double

    public init(
        id: String,
        sprite: CharacterID,
        x: Double,
        y: Double,
        offsetX: Double = 0.0,
        offsetY: Double = 0.0,
        scale: Double = 1.0,
        rotationDegrees: Double = 0.0,
        isFlipped: Bool = false,
        caption: String? = nil,
        zIndex: Double = 1.0,
        isSnappyStopMotion: Bool = false,
        hasCandleGlow: Bool = false,
        opacity: Double = 1.0
    ) {
        self.id = id
        self.sprite = sprite
        self.x = x
        self.y = y
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.scale = scale
        self.rotationDegrees = rotationDegrees
        self.isFlipped = isFlipped
        self.caption = caption
        self.zIndex = zIndex
        self.isSnappyStopMotion = isSnappyStopMotion
        self.hasCandleGlow = hasCandleGlow
        self.opacity = opacity
    }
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

/// Deterministic, 16 Hz smooth animation & choreography state machine:
/// - Slow, laconic seated core activities switching randomly every ~10 minutes (8–12 min) via real prop transitions
/// - 3 blocking tactics: Candlelight Reading, Tight Pyramid, Angel Drop
/// - 2 dismissal exits randomly alternating between Cartwheel (4 Hz as-is) and Angel Carry (16 Hz smooth)
public struct EscalationEngine: Equatable, Sendable {
    public static let maxPokeActors = 8
    /// Smooth simulation step (16 Hz).
    public static let smoothStepSeconds = 0.0625
    /// Original 4 Hz cadence preserved strictly for cartwheel-off exit.
    public static let cartwheelStepSeconds = 0.25
    /// Duration of each exit choreography before actors finish clearing.
    public static let exitDurationSeconds = 2.75
    /// Base sprite frame size in macOS points (must match StageOverlayView).
    public static let baseSpritePoints = 140.0
    /// Minimum & maximum seconds before calm Blemmi switches core activity (8–12 minutes, ~10 min average).
    public static let minActivitySwitchSeconds = 480.0
    public static let maxActivitySwitchSeconds = 720.0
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

    public private(set) var currentSeatedActivity: SeatedActivity = .reading
    public private(set) var nextSeatedActivity: SeatedActivity? = nil
    public private(set) var activeScenario: BlockingScenario = .candlelight
    public private(set) var activeExit: ExitChoreography? = nil
    public private(set) var stageActors: [StageActor] = []

    /// Optional forced scenario / exit for previewing a specific routine.
    public var preferredScenario: BlockingScenario? = nil
    public var preferredExit: ExitChoreography? = nil

    private var stepSeed: Int = 0
    private var rngState: UInt64 = 0x5EED_B1E3_1400
    private var activityElapsed: Double = 0.0
    private var currentActivityLimitSeconds: Double = 600.0
    private var transitionElapsed: Double? = nil
    private var warningAnimElapsed: Double = 0.0
    private var scenarioElapsed: Double = 0.0
    private var exitElapsed: Double = 0.0
    private var exitSnapshots: [ExitSnapshotActor] = []
    private var pokeExtras: [StageActor] = []
    private var recoveryMessageSecondsRemaining: Int = 0

    public init(seed: UInt64? = nil) {
        if let seed {
            self.rngState = seed == 0 ? 1 : seed
        } else {
            self.rngState = UInt64.random(in: 1...UInt64.max)
        }
        self.currentActivityLimitSeconds = Self.nextSwitchInterval(state: &self.rngState)
    }

    /// True while an exit choreography (cartwheel or angel carry) is playing out.
    public var isExiting: Bool {
        activeExit != nil
    }

    /// Effective screen dimming opacity (Candlelight Reading dims deeper to highlight the candles!).
    public var effectiveDimOpacity: Double {
        if activeExit != nil {
            let fade = max(0.0, 1.0 - (exitElapsed / Self.exitDurationSeconds))
            let base = activeScenario == .candlelight ? 0.62 : tier.dimOpacity
            return base * fade
        }
        guard tier >= .admonition else { return tier.dimOpacity }
        if activeScenario == .candlelight {
            let ramp = min(1.0, scenarioElapsed / 2.2)
            return lerp(0.24, 0.64, ramp)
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
                cornerCharacter = .blemmiDone
                cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.returnToTask, seed: stepSeed)
                recoveryMessageSecondsRemaining = 3

                if hadActors {
                    beginExitChoreography()
                } else {
                    stageActors.removeAll()
                    pokeExtras.removeAll()
                }
            } else if recoveryMessageSecondsRemaining > 0 {
                recoveryMessageSecondsRemaining -= 1
                if recoveryMessageSecondsRemaining == 0 {
                    cornerMessage = nil
                    updateCornerIdleFrame()
                }
            } else {
                calmStreakSeconds += 1
                updateCornerIdleFrame()
            }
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
                pokeExtras.removeAll()
                activeScenario = preferredScenario ?? Self.scenarioForEpisode(totalDistractionEpisodes)
            }

            distractedStreakSeconds += 1
            activeReason = reason

            let previousTier = tier
            let newTier = Self.tier(forDistractedSeconds: distractedStreakSeconds)
            tier = newTier

            switch newTier {
            case .calm:
                updateCornerIdleFrame()
            case .warning:
                cornerCharacter = .blemmiWatching
                if previousTier == .calm || distractedStreakSeconds == 3 {
                    cornerMessage = warningLine(for: reason)
                }
            case .admonition:
                cornerCharacter = activeScenario == .candlelight ? .blemmiRead1 : .blemmiTorch
                if previousTier < .admonition {
                    cornerMessage = scenarioOpeningLine(for: activeScenario)
                }
            case .multiplying:
                cornerCharacter = activeScenario == .candlelight ? .blemmiConjure1 : .blemmiCharging
                if previousTier < .multiplying {
                    cornerMessage = activeScenario == .candlelight
                        ? "more light."
                        : AdmonitionLines.pick(from: CharacterID.blemmiCharging.quips, seed: stepSeed)
                }
            case .siege:
                cornerCharacter = activeScenario == .candlelight ? .blemmiRead2 : .blemmiCharging
                if previousTier < .siege || distractedStreakSeconds % 7 == 0 {
                    cornerMessage = activeScenario == .candlelight
                        ? "cozy."
                        : AdmonitionLines.pick(from: AdmonitionLines.siegeLines, seed: stepSeed)
                }
            }

            rebuildStageActors()
            return newTier > previousTier
        }
    }

    /// Advances smooth animation frames & choreography (called at 16 Hz, dt = 0.0625s).
    public mutating func stepAnimation(dt: Double = EscalationEngine.smoothStepSeconds) {
        if activeExit != nil {
            exitElapsed += dt
            if exitElapsed >= Self.exitDurationSeconds {
                activeExit = nil
                exitElapsed = 0
                exitSnapshots.removeAll()
                stageActors.removeAll()
                pokeExtras.removeAll()
            } else {
                rebuildExitActors()
            }
            if recoveryMessageSecondsRemaining == 0 && tier == .calm {
                advanceCalmActivityClock(dt: dt)
                updateCornerIdleFrame()
            }
            return
        }

        if tier == .calm {
            advanceCalmActivityClock(dt: dt)
            if recoveryMessageSecondsRemaining == 0 {
                updateCornerIdleFrame()
            }
            return
        }

        if tier >= .admonition {
            scenarioElapsed += dt
            rebuildStageActors()
        } else if tier == .warning {
            warningAnimElapsed += dt
            let cycle = warningAnimElapsed.truncatingRemainder(dividingBy: 2.0)
            cornerCharacter = cycle > 1.5 ? .blemmiPointing : .blemmiWatching
        }
    }

    /// Triggered when the user clicks/pokes Blemmi while distracted: adds an extra Blemmi onto the stage.
    @discardableResult
    public mutating func pokeFigure() -> StageActor? {
        guard tier >= .warning else { return nil }
        guard pokeExtras.count < Self.maxPokeActors else {
            cornerMessage = "full."
            return nil
        }
        stepSeed += 7
        let idx = pokeExtras.count
        let x = 0.16 + Double((idx * 29 + stepSeed * 11) % 68) / 100.0
        let y = 0.24 + Double((idx * 37 + stepSeed * 13) % 52) / 100.0
        let actor = StageActor(
            id: "poke-\(idx)-\(stepSeed)",
            sprite: .blemmiWatching,
            x: x,
            y: y,
            scale: 1.0,
            rotationDegrees: Double(((idx * 7) % 9) - 4),
            isFlipped: idx % 2 == 1,
            caption: AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed),
            zIndex: 8.0 + Double(idx) * 0.1
        )
        pokeExtras.append(actor)
        cornerCharacter = .blemmiCharging
        cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed + 1)
        rebuildStageActors()
        return actor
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
        pokeExtras.removeAll()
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

    // MARK: - Slow, Laconic ~10-Minute Core Activity Scheduler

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
            // Pick a different core activity randomly and start the smooth put-down -> rest -> pick-up sequence
            let others = SeatedActivity.allCases.filter { $0 != currentSeatedActivity }
            let idx = Int(Self.nextRandom(&rngState) % UInt64(others.count))
            nextSeatedActivity = others[idx]
            transitionElapsed = 0.0
        }
    }

    private mutating func updateCornerIdleFrame() {
        if let tr = transitionElapsed, let next = nextSeatedActivity {
            if tr < 0.55 {
                cornerCharacter = currentSeatedActivity.reachSprite
            } else if tr < 1.25 {
                cornerCharacter = .blemmiSeatedRest
            } else {
                cornerCharacter = next.reachSprite
            }
            return
        }
        cornerCharacter = currentSeatedActivity.sampleSprite(atTime: activityElapsed)
    }

    // MARK: - Blocking Tactics (Constant Blemmi Size + 16 Hz Smooth)

    private mutating func rebuildStageActors() {
        guard tier >= .admonition else {
            stageActors = pokeExtras
            return
        }

        var actors: [StageActor]
        switch activeScenario {
        case .candlelight:
            actors = buildCandlelightActors(t: scenarioElapsed)
        case .pyramid:
            actors = buildPyramidActors(t: scenarioElapsed)
        case .angelDrop:
            actors = buildAngelDropActors(t: scenarioElapsed)
        }

        let updatedPokes = pokeExtras.enumerated().map { idx, base -> StageActor in
            var copy = base
            let phase = scenarioElapsed * 1.6 + Double(idx) * 1.1
            let slot = Int(phase) % 3
            copy.sprite = (slot == 0) ? .blemmiPointing : (slot == 1 ? .blemmiCharging : .blemmiWatching)
            copy.rotationDegrees = sin(phase * 1.2) * 3.0
            return copy
        }
        actors.append(contentsOf: updatedPokes)
        stageActors = actors
    }

    /// Blocking Tactic 1: Dimmed screen + Blemmi calmly reading its book in front of the window
    /// while laconically conjuring flickering medieval beeswax candles over and over again!
    private func buildCandlelightActors(t: Double) -> [StageActor] {
        var result: [StageActor] = []
        let centerX = 0.50
        let centerY = 0.56

        // Artfully arranged candle offsets in points around the seated Blemmi
        let candleOffsets: [(dx: Double, dy: Double, scale: Double)] = [
            (-130, 14, 0.72),
            (132, 16, 0.72),
            (-215, 42, 0.76),
            (218, 40, 0.76),
            (-92, -38, 0.64),
            (96, -36, 0.64),
            (-290, 12, 0.74),
            (292, 14, 0.74),
            (-175, -52, 0.66),
            (178, -50, 0.66),
            (-255, -24, 0.68),
            (258, -22, 0.68),
            (-350, 44, 0.74),
            (352, 42, 0.74)
        ]

        // Every 2.2 seconds, Blemmi laconically raises a hand and conjures another candle
        let conjureInterval = 2.2
        let candleCount = min(candleOffsets.count, Int(t / conjureInterval))
        let cyclePos = t.truncatingRemainder(dividingBy: conjureInterval)
        let isConjuringNext = candleCount < candleOffsets.count && cyclePos >= (conjureInterval - 0.85)

        // Render all conjured flickering candles with warm radial glow halos
        let candleSprites: [CharacterID] = [.candle1, .candle2, .candle3]
        for idx in 0..<candleCount {
            let slot = candleOffsets[idx]
            let spawnedAt = Double(idx + 1) * conjureInterval
            let age = max(0.0, t - spawnedAt)
            let fadeIn = min(1.0, age / 0.45)
            // Desynchronized gentle flicker per candle (~4-5 Hz flame dance)
            let flameIdx = Int(t * 4.5 + Double(idx) * 1.7) % candleSprites.count

            result.append(StageActor(
                id: "candle-\(idx)",
                sprite: candleSprites[flameIdx],
                x: centerX,
                y: centerY,
                offsetX: slot.dx,
                offsetY: slot.dy,
                scale: slot.scale * (0.85 + 0.15 * fadeIn),
                rotationDegrees: 0,
                isFlipped: idx % 2 == 1,
                caption: nil,
                zIndex: slot.dy < 0 ? 1.5 : 4.5,
                hasCandleGlow: true,
                opacity: fadeIn
            ))
        }

        // Seated Blemmi in front of the dimmed window, reading calmly by candlelight
        // (Exact uniform scale = 1.15 across ALL frames so Blemmi never changes size!)
        let blemmiSprite: CharacterID
        let caption: String?
        if isConjuringNext {
            let sub = cyclePos - (conjureInterval - 0.85)
            blemmiSprite = sub < 0.42 ? .blemmiConjure1 : .blemmiConjure2
            caption = (candleCount == 0 || candleCount == 3) ? "poof." : nil
        } else {
            blemmiSprite = SeatedActivity.reading.sampleSprite(atTime: t)
            caption = t < 2.0 ? "too bright." : nil
        }

        result.append(StageActor(
            id: "candle-reader",
            sprite: blemmiSprite,
            x: centerX,
            y: centerY,
            offsetX: 0,
            offsetY: 16,
            scale: 1.15,
            rotationDegrees: 0,
            caption: caption,
            zIndex: 3.0
        ))

        return result
    }

    /// Blocking Tactic 2: Tightly stacked 3-tier Blemmi pyramid with exact point-space shoulder contact,
    /// plus an Angel setting a chilled seated Blemmi along the bottom edge.
    private func buildPyramidActors(t: Double) -> [StageActor] {
        struct Slot {
            let id: String
            let offX: Double
            let offY: Double
            let enterAt: Double
            let fromLeft: Bool
            let isApex: Bool
            let z: Double
        }

        let col = Self.pyramidColStepX
        let row = Self.pyramidRowStepY
        let anchorX = 0.50
        let anchorY = 0.72

        let slots: [Slot] = [
            Slot(id: "pyr-b0", offX: -col, offY: 0, enterAt: 0.0, fromLeft: true, isApex: false, z: 1),
            Slot(id: "pyr-b1", offX: 0, offY: 0, enterAt: 0.85, fromLeft: false, isApex: false, z: 1),
            Slot(id: "pyr-b2", offX: col, offY: 0, enterAt: 1.7, fromLeft: false, isApex: false, z: 1),
            Slot(id: "pyr-m0", offX: -col * 0.5, offY: -row, enterAt: 2.8, fromLeft: true, isApex: false, z: 2),
            Slot(id: "pyr-m1", offX: col * 0.5, offY: -row, enterAt: 3.7, fromLeft: false, isApex: false, z: 2),
            Slot(id: "pyr-top", offX: 0, offY: -row * 2.0, enterAt: 4.8, fromLeft: true, isApex: true, z: 3)
        ]

        var result: [StageActor] = []
        for (idx, slot) in slots.enumerated() {
            guard t >= slot.enterAt else { continue }
            let localT = t - slot.enterAt
            let hopDur = 1.0
            let rawP = min(1.0, localT / hopDur)
            let p = easeOutCubic(rawP)

            let startOffX = slot.fromLeft ? -320.0 : 320.0
            let startOffY = 40.0
            let curOffX = lerp(startOffX, slot.offX, p)
            let hopArcY = rawP < 1.0 ? sin(rawP * .pi) * 140.0 : 0.0
            let curOffY = lerp(startOffY, slot.offY, p) - hopArcY

            let sprite: CharacterID
            let tilt: Double
            let caption: String?
            if rawP < 1.0 {
                sprite = rawP < 0.5 ? .blemmiCharging : .blemmiBrace
                tilt = (slot.fromLeft ? 1.0 : -1.0) * sin(rawP * .pi) * 12.0
                caption = nil
            } else if slot.isApex {
                let beat = Int(localT * 0.9) % 3
                sprite = (beat == 0) ? .blemmiPointing : (beat == 1 ? .blemmiCharging : .blemmiWatching)
                tilt = sin(localT * 2.2) * 3.0
                caption = "hup. stack."
            } else {
                sprite = .blemmiBrace
                tilt = sin(localT * 1.8 + Double(idx) * 1.7) * 2.0
                caption = (idx == 1 && t < 4.8) ? "oof." : nil
            }

            result.append(StageActor(
                id: slot.id,
                sprite: sprite,
                x: anchorX,
                y: anchorY,
                offsetX: curOffX,
                offsetY: curOffY,
                scale: 1.0,
                rotationDegrees: tilt,
                isFlipped: slot.isApex && Int(localT * 0.5) % 2 == 1,
                caption: caption,
                zIndex: slot.z
            ))
        }

        if t >= 7.0 {
            result.append(contentsOf: angelSingleDrop(
                prefix: "pyr-angel",
                localT: t - 7.0,
                dropX: 0.22,
                dropY: 0.86,
                zBase: 5.0,
                actorSeed: 101 + stepSeed
            ))
        }
        return result
    }

    /// Blocking Tactic 3: Angel descends smoothly from top of screen with exact shoulder grip
    /// and sets Blemmis along the bottom edge, where each runs a slow, desynchronized seated activity!
    private func buildAngelDropActors(t: Double) -> [StageActor] {
        let dropSlots: [Double] = [0.20, 0.36, 0.52, 0.68, 0.12]
        let cycleDuration = 3.5
        var result: [StageActor] = []

        for (idx, dropX) in dropSlots.enumerated() {
            let startAt = Double(idx) * cycleDuration
            guard t >= startAt else { break }
            let localT = t - startAt
            result.append(contentsOf: angelSingleDrop(
                prefix: "angel-drop-\(idx)",
                localT: localT,
                dropX: dropX,
                dropY: 0.86,
                zBase: 2.0 + Double(idx) * 0.2,
                actorSeed: (idx + 1) * 37 + stepSeed
            ))
        }
        return result
    }

    /// Reusable Angel delivery helper with exact hand-to-shoulder contact and uniform Blemmi size (scale = 1.0).
    private func angelSingleDrop(
        prefix: String,
        localT: Double,
        dropX: Double,
        dropY: Double,
        zBase: Double,
        actorSeed: Int
    ) -> [StageActor] {
        var actors: [StageActor] = []
        let flapSprite: CharacterID = (Int(localT * 4.5) % 2 == 0) ? .angelCarry1 : .angelCarry2

        if localT < 1.5 {
            let p = easeOutCubic(localT / 1.5)
            let blemmiY = lerp(-0.08, dropY, p)
            let gentleSway = sin(localT * 4.2) * 2.8 * (1.0 - p)
            actors.append(StageActor(
                id: "\(prefix)-angel",
                sprite: flapSprite,
                x: dropX,
                y: blemmiY,
                offsetY: Self.angelGripOffsetY,
                scale: 1.12,
                caption: p > 0.35 && p < 0.85 ? "down yon." : nil,
                zIndex: zBase + 1.0
            ))
            actors.append(StageActor(
                id: "\(prefix)-blemmi",
                sprite: .blemmiWatching,
                x: dropX,
                y: blemmiY,
                scale: 1.0,
                rotationDegrees: gentleSway,
                caption: p > 0.5 ? "uhh." : nil,
                zIndex: zBase
            ))
        } else {
            let seatedTime = localT - 1.5
            let placedSprite: CharacterID = seatedTime < 0.45
                ? .blemmiSeatedRest
                : CharacterID.desynchronizedSeatedFrame(atTime: seatedTime, actorSeed: actorSeed)

            actors.append(StageActor(
                id: "\(prefix)-blemmi",
                sprite: placedSprite,
                x: dropX,
                y: dropY,
                scale: 1.0,
                caption: seatedTime < 1.1 ? "mhm." : nil,
                zIndex: zBase
            ))

            if localT < 3.0 {
                let upP = easeInQuad((localT - 1.5) / 1.5)
                let angelY = lerp(dropY, -0.18, upP)
                actors.append(StageActor(
                    id: "\(prefix)-angel",
                    sprite: flapSprite,
                    x: dropX,
                    y: angelY,
                    offsetY: Self.angelGripOffsetY * (1.0 - upP),
                    scale: 1.12,
                    zIndex: zBase + 1.0
                ))
            }
        }
        return actors
    }

    // MARK: - Dismissal Exits (Randomly Switches Between Angel Carry and Cartwheel Only)

    private mutating func beginExitChoreography() {
        let relevant = stageActors.filter { $0.sprite.kind == .blemmye || $0.sprite.kind == .candle }
        guard !relevant.isEmpty else {
            stageActors.removeAll()
            pokeExtras.removeAll()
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

        // Any conjured candles gently snuff & fade away as Blemmis exit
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
            // PRESERVED EXACTLY AS-IS: quantized to original 4 Hz (0.25s) stop-motion cartwheel!
            let discreteTick = Int(exitElapsed / Self.cartwheelStepSeconds)
            let quantizedElapsed = Double(discreteTick) * Self.cartwheelStepSeconds
            let qp = min(1.0, quantizedElapsed / Self.exitDurationSeconds)

            for (idx, snap) in blemmiSnaps.enumerated() {
                let targetX = snap.goRight ? 1.18 : -0.18
                let x = lerp(snap.startX, targetX, qp)
                let offX = lerp(snap.startOffsetX, 0.0, qp)
                let bounce = abs(sin(qp * .pi * 5.0)) * 0.045
                let y = min(0.88, snap.startY + qp * 0.12) - bounce
                let offY = lerp(snap.startOffsetY, 0.0, qp)
                let frameStep = (discreteTick + idx) % 3
                let sprite: CharacterID = (frameStep == 1) ? .blemmiCartwheel2 : .blemmiCartwheel1
                let flipped = (frameStep == 2) ? !snap.goRight : snap.goRight
                actors.append(StageActor(
                    id: snap.id,
                    sprite: sprite,
                    x: x,
                    y: y,
                    offsetX: offX,
                    offsetY: offY,
                    scale: snap.startScale,
                    rotationDegrees: 0,
                    isFlipped: flipped,
                    caption: (idx == 0 && qp < 0.45) ? "whee." : nil,
                    zIndex: 3.0 + Double(idx) * 0.1,
                    isSnappyStopMotion: true
                ))
            }

        case .angelCarryOff:
            // Smooth 16 Hz High Gothic Angels swoop down to shoulder contact and carry Blemmis off the top!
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
                    let dangleTilt = sin(exitElapsed * 5.2 + Double(idx)) * 3.5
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
        case .angelDrop: return "aloft."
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
}
