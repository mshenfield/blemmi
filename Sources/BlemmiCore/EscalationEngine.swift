import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm Blemmi hangs out in the corner with natural idle animations & transitions.
    case calm = 0
    /// 1-3s off-task. Blemmi grabs club & riveted shield and grumbles.
    case warning = 1
    /// 4-10s off-task. Lights dim slightly; the active Blemmi choreography begins over the window.
    case admonition = 2
    /// 11-20s off-task. Choreography intensifies.
    case multiplying = 3
    /// 21s+ off-task. Full siege twilight + maximum antics.
    case siege = 4

    public static func < (lhs: EscalationTier, rhs: EscalationTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Screen dimming opacity (0.0 = clear, up to 0.48 = twilight).
    public var dimOpacity: Double {
        switch self {
        case .calm: return 0.0
        case .warning: return 0.0
        case .admonition: return 0.18
        case .multiplying: return 0.34
        case .siege: return 0.48
        }
    }
}

/// Choreographed blocking scenarios played over the distracting window.
public enum BlockingScenario: String, Codable, CaseIterable, Identifiable, Sendable {
    case pyramid
    case budAndCatch
    case budAndSwallow
    case angelDrop

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .pyramid: return "Pyramid"
        case .budAndCatch: return "Bud & Catch"
        case .budAndSwallow: return "Bud & Swallow"
        case .angelDrop: return "Angel Drop"
        }
    }

    public var summary: String {
        switch self {
        case .pyramid: return "Blemmis stack shoulder-to-shoulder into a tight pyramid over the window."
        case .budAndCatch: return "Throws a baby Blemmi, grows, buds organically, and plays catch."
        case .budAndSwallow: return "Grows a lump into a baby Blemmi and swallows them to swell huge."
        case .angelDrop: return "Angel descends from the top to set Blemmis along the bottom."
        }
    }
}

/// Dismissal choreography played when the user returns to work or closes the distracting window.
public enum ExitChoreography: String, Codable, CaseIterable, Identifiable, Sendable {
    case cartwheelOff
    case angelCarryOff
    case swallowChain

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .cartwheelOff: return "Cartwheel off"
        case .angelCarryOff: return "Angel carry"
        case .swallowChain: return "Swallow chain"
        }
    }
}

/// A single animated actor rendered on the full-screen transparent stage overlay.
/// Position = `(x * screenWidth + offsetX, y * screenHeight + offsetY)`.
/// Using point-based `offsetX`/`offsetY` guarantees exact physical contact (stacked feet on shoulders,
/// angel hands gripping shoulders) regardless of Mac screen size or aspect ratio.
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
    /// When true (cartwheel exit), preserves crunchy 4 fps stop-motion feel instead of smooth 16 fps motion.
    public var isSnappyStopMotion: Bool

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
        isSnappyStopMotion: Bool = false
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
    }
}

private struct ExitSnapshotActor: Equatable, Sendable {
    let id: String
    let startX: Double
    let startY: Double
    let startOffsetX: Double
    let startOffsetY: Double
    let startScale: Double
    let goRight: Bool
}

/// Deterministic, 16 Hz smooth animation & choreography state machine (with cartwheel preserved at 4 Hz).
public struct EscalationEngine: Equatable, Sendable {
    public static let maxPokeActors = 8
    /// Standard smooth simulation step (16 Hz = 4x smoother than original 4 Hz).
    public static let smoothStepSeconds = 0.0625
    /// Original 4 Hz cadence preserved strictly for cartwheel-off exit.
    public static let cartwheelStepSeconds = 0.25
    /// Duration of each exit choreography before actors finish clearing.
    public static let exitDurationSeconds = 2.75
    /// Base sprite frame size in macOS points (must match StageOverlayView).
    public static let baseSpritePoints = 136.0

    // Measured exact contact offsets (in points at baseSpritePoints = 136):
    // blemmi_brace: center_top=0.105, feet_bot=0.941 -> feet touch shoulders cleanly at 102pt vertical step
    private static let pyramidColStepX = 82.0
    private static let pyramidRowStepY = 102.0
    // Angel outstretched hands grip carried Blemmi's flat shoulders at 64pt above Blemmi center
    private static let angelGripOffsetY = -64.0

    public private(set) var tier: EscalationTier = .calm
    public private(set) var distractedStreakSeconds: Int = 0
    public private(set) var calmStreakSeconds: Int = 0
    public private(set) var cornerCharacter: CharacterID = .blemmiWorking
    public private(set) var cornerMessage: String? = nil
    public private(set) var activeReason: DistractionReason? = nil
    public private(set) var totalDistractionEpisodes: Int = 0

    public private(set) var activeScenario: BlockingScenario = .pyramid
    public private(set) var activeExit: ExitChoreography? = nil
    public private(set) var stageActors: [StageActor] = []

    /// Optional forced scenario / exit for previewing a specific routine.
    public var preferredScenario: BlockingScenario? = nil
    public var preferredExit: ExitChoreography? = nil

    private var stepSeed: Int = 0
    private var calmAnimElapsed: Double = 0.0
    private var warningAnimElapsed: Double = 0.0
    private var scenarioElapsed: Double = 0.0
    private var exitElapsed: Double = 0.0
    private var exitSnapshots: [ExitSnapshotActor] = []
    private var pokeExtras: [StageActor] = []
    private var recoveryMessageSecondsRemaining: Int = 0

    public init() {}

    /// True while an exit choreography (cartwheel, angel carry, or swallow chain) is playing out.
    public var isExiting: Bool {
        activeExit != nil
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
                cornerCharacter = .blemmiTorch
                if previousTier < .admonition {
                    cornerMessage = scenarioOpeningLine(for: activeScenario)
                }
            case .multiplying:
                cornerCharacter = .blemmiCharging
                if previousTier < .multiplying {
                    cornerMessage = AdmonitionLines.pick(from: CharacterID.blemmiCharging.quips, seed: stepSeed)
                }
            case .siege:
                cornerCharacter = .blemmiCharging
                if previousTier < .siege || distractedStreakSeconds % 7 == 0 {
                    cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.siegeLines, seed: stepSeed)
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
                calmAnimElapsed += dt
                updateCornerIdleFrame()
            }
            return
        }

        if tier == .calm {
            calmAnimElapsed += dt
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
            let cycle = warningAnimElapsed.truncatingRemainder(dividingBy: 1.8)
            cornerCharacter = cycle > 1.35 ? .blemmiPointing : .blemmiWatching
        }
    }

    /// Triggered when the user clicks/pokes Blemmi while distracted: buds off an extra Blemmi onto the stage.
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
            sprite: .blemmiBud2,
            x: x,
            y: y,
            scale: 0.92,
            rotationDegrees: Double(((idx * 7) % 11) - 5),
            isFlipped: idx % 2 == 1,
            caption: AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed),
            zIndex: 8.0 + Double(idx) * 0.1
        )
        pokeExtras.append(actor)
        cornerCharacter = .blemmiBud2
        cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed + 1)
        rebuildStageActors()
        return actor
    }

    /// Manually triggers an exit choreography (useful for previews and tests).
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
        calmAnimElapsed = 0
        warningAnimElapsed = 0
        cornerCharacter = .blemmiWorking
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

    public static func exitForEpisode(_ episode: Int) -> ExitChoreography {
        let all = ExitChoreography.allCases
        return all[max(0, episode - 1) % all.count]
    }

    // MARK: - Natural Intermediate-Frame Idle Loop

    private mutating func updateCornerIdleFrame() {
        cornerCharacter = CharacterID.seatedIdleFrame(atTime: calmAnimElapsed, actorSeed: 0)
    }

    // MARK: - Blocking Scenario Choreographies (Smooth 16 Hz + Exact Point-Space Contact)

    private mutating func rebuildStageActors() {
        guard tier >= .admonition else {
            stageActors = pokeExtras
            return
        }

        var actors: [StageActor]
        switch activeScenario {
        case .pyramid:
            actors = buildPyramidActors(t: scenarioElapsed)
        case .budAndCatch:
            actors = buildBudAndCatchActors(t: scenarioElapsed)
        case .budAndSwallow:
            actors = buildBudAndSwallowActors(t: scenarioElapsed)
        case .angelDrop:
            actors = buildAngelDropActors(t: scenarioElapsed)
        }

        // Keep any poked extra Blemmis smoothly rocking
        let updatedPokes = pokeExtras.enumerated().map { idx, base -> StageActor in
            var copy = base
            let phase = scenarioElapsed * 2.2 + Double(idx) * 1.1
            let slot = Int(phase) % 3
            copy.sprite = (slot == 0) ? .blemmiPointing : (slot == 1 ? .blemmiCharging : .blemmiWatching)
            copy.rotationDegrees = sin(phase * 1.5) * 4.0
            return copy
        }
        actors.append(contentsOf: updatedPokes)
        stageActors = actors
    }

    /// Scenario 1: Tightly stacked 3-tier Blemmy pyramid over the middle of the window,
    /// using exact point offsets so every Blemmi's feet literally rest on the shoulders below.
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
            // Base row (3 bracing Blemmis shoulder-to-shoulder, hands touching)
            Slot(id: "pyr-b0", offX: -col, offY: 0, enterAt: 0.0, fromLeft: true, isApex: false, z: 1),
            Slot(id: "pyr-b1", offX: 0, offY: 0, enterAt: 0.8, fromLeft: false, isApex: false, z: 1),
            Slot(id: "pyr-b2", offX: col, offY: 0, enterAt: 1.6, fromLeft: false, isApex: false, z: 1),
            // Middle row (2 Blemmis literally standing on base row's flat shoulders & hands)
            Slot(id: "pyr-m0", offX: -col * 0.5, offY: -row, enterAt: 2.7, fromLeft: true, isApex: false, z: 2),
            Slot(id: "pyr-m1", offX: col * 0.5, offY: -row, enterAt: 3.6, fromLeft: false, isApex: false, z: 2),
            // Apex Blemmi literally standing on middle row's shoulders
            Slot(id: "pyr-top", offX: 0, offY: -row * 2.0, enterAt: 4.7, fromLeft: true, isApex: true, z: 3)
        ]

        var result: [StageActor] = []
        for (idx, slot) in slots.enumerated() {
            guard t >= slot.enterAt else { continue }
            let localT = t - slot.enterAt
            let hopDur = 0.95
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
                tilt = (slot.fromLeft ? 1.0 : -1.0) * sin(rawP * .pi) * 14.0
                caption = nil
            } else if slot.isApex {
                let beat = Int(localT * 1.4) % 3
                sprite = (beat == 0) ? .blemmiPointing : (beat == 1 ? .blemmiCharging : .blemmiWatching)
                tilt = sin(localT * 3.0) * 3.5
                caption = "hup. stack."
            } else {
                // Gentle desynchronized bracing wobble so pyramid feels alive
                sprite = .blemmiBrace
                tilt = sin(localT * 2.3 + Double(idx) * 1.7) * 2.2
                caption = (idx == 1 && t < 4.7) ? "oof." : nil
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
                isFlipped: slot.isApex && Int(localT * 0.7) % 2 == 1,
                caption: caption,
                zIndex: slot.z
            ))
        }

        // After pyramid is built, an Angel swoops down and seats a chilled Blemmi at the bottom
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

    /// Scenario 2: One Blemmi throws a Baby Blemmi onto the window -> grows smoothly ->
    /// grows an organic lump/tumor that buds off a second Blemmi -> buds off a third Baby Blemmi ->
    /// plays smooth back-and-forth game of catch from hand to hand!
    private func buildBudAndCatchActors(t: Double) -> [StageActor] {
        var result: [StageActor] = []
        let centerX = 0.50
        let centerY = 0.58
        let leftOffX = -145.0
        let rightOffX = 145.0

        // Phase 0 (0.0 - 1.6s): Launcher tosses Baby Blemmi from outstretched hands in smooth arc
        if t < 1.6 {
            let p = min(1.0, t / 1.35)
            let launcherSprite: CharacterID = (t < 0.85) ? .blemmiThrow : .blemmiWatching
            result.append(StageActor(
                id: "catch-launcher",
                sprite: launcherSprite,
                x: centerX,
                y: centerY,
                offsetX: -320,
                offsetY: 14,
                scale: 0.96,
                caption: t < 0.85 ? "yeet." : nil,
                zIndex: 1
            ))
            // Launches directly from launcher's raised hands (-274, -18) to leftOffX
            let bx = lerp(-274.0, leftOffX, p)
            let by = lerp(-18.0, 12.0, p) - sin(p * .pi) * 165.0
            result.append(StageActor(
                id: "catch-left",
                sprite: .blemmiBaby,
                x: centerX,
                y: centerY,
                offsetX: bx,
                offsetY: by,
                scale: 0.48,
                rotationDegrees: p * 360.0,
                caption: p < 0.7 ? "wee!" : nil,
                zIndex: 3
            ))
            return result
        }

        // Phase 1 (1.6 - 3.0s): Baby lands and smoothly grows to full size
        if t < 3.0 {
            let p = easeInOutQuad((t - 1.6) / 1.4)
            let scale = lerp(0.48, 1.0, p)
            let sprite: CharacterID = p < 0.65 ? .blemmiBaby : .blemmiWatching
            result.append(StageActor(
                id: "catch-left",
                sprite: sprite,
                x: centerX,
                y: centerY,
                offsetX: leftOffX,
                offsetY: lerp(12.0, 0.0, p),
                scale: scale,
                caption: p < 0.6 ? "buh..." : "hrrm.",
                zIndex: 2
            ))
            return result
        }

        // Phase 2 (3.0 - 5.6s): Organic 3-stage tumor budding (lump -> emerging face -> pinch-off) -> hops right & grows
        if t < 5.6 {
            let localT = t - 3.0
            // Flip left Blemmi so the tumor buds on its right side (facing toward center/right!)
            let leftSprite: CharacterID
            let leftCaption: String?
            if localT < 0.65 {
                leftSprite = .blemmiBudLump
                leftCaption = "hmm?"
            } else if localT < 1.30 {
                leftSprite = .blemmiBud1
                leftCaption = "bloop."
            } else if localT < 1.75 {
                leftSprite = .blemmiBud2
                leftCaption = "pop!"
            } else {
                leftSprite = .blemmiWatching
                leftCaption = nil
            }

            result.append(StageActor(
                id: "catch-left",
                sprite: leftSprite,
                x: centerX,
                y: centerY,
                offsetX: leftOffX,
                offsetY: 0,
                scale: 1.0,
                isFlipped: localT < 1.75,
                caption: leftCaption,
                zIndex: 2
            ))

            if localT >= 1.55 {
                let hp = min(1.0, (localT - 1.55) / 1.05)
                let eased = easeOutCubic(hp)
                // Starts right where the pinched stalk released (+58pt from leftOffX)
                let rx = lerp(leftOffX + 58.0, rightOffX, eased)
                let ry = -sin(hp * .pi) * 90.0
                let rScale = lerp(0.50, 1.0, easeInOutQuad(hp))
                let rSprite: CharacterID = hp < 0.72 ? .blemmiBaby : .blemmiBrace
                result.append(StageActor(
                    id: "catch-right",
                    sprite: rSprite,
                    x: centerX,
                    y: centerY,
                    offsetX: rx,
                    offsetY: ry,
                    scale: rScale,
                    isFlipped: true,
                    caption: hp >= 0.75 ? "hup." : "meep.",
                    zIndex: 2
                ))
            }
            return result
        }

        // Phase 3 (5.6 - 7.6s): Organic 3-stage tumor budding of the third Baby Blemmi to toss!
        if t < 7.6 {
            let localT = t - 5.6
            let leftSprite: CharacterID
            let caption: String?
            if localT < 0.6 {
                leftSprite = .blemmiBudLump
                caption = "lump."
            } else if localT < 1.2 {
                leftSprite = .blemmiBud1
                caption = "bloop."
            } else {
                leftSprite = .blemmiBud2
                caption = "pop. ball."
            }

            result.append(StageActor(
                id: "catch-left",
                sprite: leftSprite,
                x: centerX,
                y: centerY,
                offsetX: leftOffX,
                offsetY: 0,
                scale: 1.0,
                isFlipped: true,
                caption: caption,
                zIndex: 2
            ))
            result.append(StageActor(
                id: "catch-right",
                sprite: .blemmiBrace,
                x: centerX,
                y: centerY,
                offsetX: rightOffX,
                offsetY: 0,
                scale: 1.0,
                isFlipped: true,
                caption: "catch!",
                zIndex: 2
            ))
            if localT >= 1.5 {
                let p = (localT - 1.5) / 0.5
                result.append(StageActor(
                    id: "catch-baby",
                    sprite: .blemmiBaby,
                    x: centerX,
                    y: centerY,
                    offsetX: lerp(leftOffX + 58.0, leftOffX + 44.0, p),
                    offsetY: lerp(-6.0, -24.0, p),
                    scale: 0.46,
                    caption: "blp.",
                    zIndex: 4
                ))
            }
            return result
        }

        // Phase 4 (7.6s+): Smooth 16 Hz back-and-forth game of catch from hand to hand!
        let catchT = t - 7.6
        let tossDuration = 1.65
        let tossIndex = Int(catchT / tossDuration)
        let p = (catchT.truncatingRemainder(dividingBy: tossDuration)) / tossDuration
        let goingRight = (tossIndex % 2 == 0)

        let leftSprite: CharacterID
        let rightSprite: CharacterID
        if goingRight {
            leftSprite = p < 0.42 ? .blemmiThrow : .blemmiWatching
            rightSprite = p > 0.68 ? .blemmiBrace : .blemmiWatching
        } else {
            rightSprite = p < 0.42 ? .blemmiThrow : .blemmiWatching
            leftSprite = p > 0.68 ? .blemmiBrace : .blemmiWatching
        }

        result.append(StageActor(
            id: "catch-left",
            sprite: leftSprite,
            x: centerX,
            y: centerY,
            offsetX: leftOffX,
            offsetY: 0,
            scale: 1.0,
            caption: (goingRight && p < 0.35) ? "hup!" : nil,
            zIndex: 2
        ))
        result.append(StageActor(
            id: "catch-right",
            sprite: rightSprite,
            x: centerX,
            y: centerY,
            offsetX: rightOffX,
            offsetY: 0,
            scale: 1.0,
            isFlipped: true,
            caption: (!goingRight && p < 0.35) ? "yeet!" : nil,
            zIndex: 2
        ))

        // Exact hand-to-hand launch & catch points
        let startHandX = goingRight ? (leftOffX + 44.0) : (rightOffX - 44.0)
        let endHandX = goingRight ? (rightOffX - 44.0) : (leftOffX + 44.0)
        let bx = lerp(startHandX, endHandX, p)
        let by = -24.0 - sin(p * .pi) * 185.0
        let spin = (goingRight ? 1.0 : -1.0) * p * 360.0

        result.append(StageActor(
            id: "catch-baby",
            sprite: .blemmiBaby,
            x: centerX,
            y: centerY,
            offsetX: bx,
            offsetY: by,
            scale: 0.48,
            rotationDegrees: spin,
            caption: (p > 0.35 && p < 0.65) ? "wee!" : nil,
            zIndex: 4
        ))

        return result
    }

    /// Scenario 3: Throws a baby Blemmi into the middle of the window -> grows ->
    /// repeatedly grows an organic tumor lump that buds into a baby Blemmi and swallows it whole,
    /// smoothly growing huge in the middle of the window!
    private func buildBudAndSwallowActors(t: Double) -> [StageActor] {
        var result: [StageActor] = []
        let centerX = 0.50
        let centerY = 0.54

        // Phase 0 (0.0 - 1.5s): Smooth toss from left into middle of window
        if t < 1.5 {
            let p = min(1.0, t / 1.35)
            result.append(StageActor(
                id: "swallow-launcher",
                sprite: t < 0.85 ? .blemmiThrow : .blemmiWatching,
                x: centerX,
                y: centerY,
                offsetX: -270,
                offsetY: 16,
                scale: 0.94,
                caption: t < 0.85 ? "toss." : nil,
                zIndex: 1
            ))
            let bx = lerp(-224.0, 0.0, p)
            let by = lerp(-14.0, 0.0, p) - sin(p * .pi) * 160.0
            result.append(StageActor(
                id: "swallow-center",
                sprite: .blemmiBaby,
                x: centerX,
                y: centerY,
                offsetX: bx,
                offsetY: by,
                scale: 0.48,
                rotationDegrees: p * 360.0,
                caption: p < 0.7 ? "meep!" : nil,
                zIndex: 3
            ))
            return result
        }

        // Phase 1 (1.5 - 2.6s): Smooth growth in center of window
        if t < 2.6 {
            let p = easeInOutQuad((t - 1.5) / 1.1)
            result.append(StageActor(
                id: "swallow-center",
                sprite: p < 0.6 ? .blemmiBaby : .blemmiWatching,
                x: centerX,
                y: centerY,
                scale: lerp(0.48, 1.0, p),
                caption: "hmm.",
                zIndex: 2
            ))
            return result
        }

        // Phase 2 (2.6s+): Smooth 3-stage organic tumor bud -> pop -> open wide -> gulp -> swell huge!
        let loopT = t - 2.6
        let cycleDuration = 3.8
        let completedGulps = min(6, Int(loopT / cycleDuration))
        let phase = loopT.truncatingRemainder(dividingBy: cycleDuration)
        let budOnRight = (completedGulps % 2 == 1) // Alternate left/right side organically
        let dir = budOnRight ? 1.0 : -1.0

        let baseScale = min(2.75, 1.0 + Double(completedGulps) * 0.28)
        let targetNextScale = min(2.75, 1.0 + Double(completedGulps + 1) * 0.28)

        let centerSprite: CharacterID
        let currentScale: Double
        var centerCaption: String? = nil

        if phase < 0.70 {
            // Stage 1: Smooth fleshy lump grows out of side
            centerSprite = .blemmiBudLump
            currentScale = baseScale
            centerCaption = "lump."
        } else if phase < 1.40 {
            // Stage 2: Tumor swells and forms a tiny face right inside the skin
            centerSprite = .blemmiBud1
            currentScale = baseScale
            centerCaption = "bloop."
        } else if phase < 1.95 {
            // Stage 3: Stalk pinches and snaps loose
            centerSprite = .blemmiBud2
            currentScale = baseScale
            centerCaption = "pop!"
        } else if phase < 2.85 {
            // Mouth opens wide and the newly detached baby arcs directly into chest mouth!
            centerSprite = .blemmiGulp1
            currentScale = baseScale
            centerCaption = "aaaah."
            let eatP = easeInOutQuad((phase - 1.95) / 0.90)
            let detachOffX = dir * (62.0 * baseScale)
            let bx = lerp(detachOffX, 0.0, eatP)
            let by = lerp(-4.0 * baseScale, -10.0 * baseScale, eatP) - sin(eatP * .pi) * (54.0 * min(1.5, baseScale))
            let bScale = lerp(0.48, 0.16, eatP)
            result.append(StageActor(
                id: "swallow-snack",
                sprite: .blemmiBaby,
                x: centerX,
                y: centerY,
                offsetX: bx,
                offsetY: by,
                scale: bScale,
                rotationDegrees: -dir * eatP * 200.0,
                caption: eatP < 0.45 ? "buh?" : nil,
                zIndex: 4
            ))
        } else {
            // Swallowed! Smoothly swells larger!
            centerSprite = .blemmiGulp2
            let swellP = easeOutCubic(min(1.0, (phase - 2.85) / 0.65))
            currentScale = lerp(baseScale, targetNextScale, swellP)
            centerCaption = completedGulps >= 3 ? "HUGE." : "glorp."
        }

        result.append(StageActor(
            id: "swallow-center",
            sprite: centerSprite,
            x: centerX,
            y: centerY,
            scale: currentScale,
            isFlipped: budOnRight && (phase < 1.95),
            caption: centerCaption,
            zIndex: 2
        ))

        return result
    }

    /// Scenario 4: Angel descends smoothly from the top of the screen gripping each Blemmi by the shoulders
    /// and sets them down along the bottom edge, where each seated Blemmi plays its own desynchronized idle routine!
    private func buildAngelDropActors(t: Double) -> [StageActor] {
        let dropSlots: [Double] = [0.20, 0.36, 0.52, 0.68, 0.12]
        let cycleDuration = 3.4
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

    /// Reusable helper: Angel swoops down smoothly with exact hand-to-shoulder contact (`offsetY = -64pt`),
    /// places the Blemmi at `(dropX, dropY)` where it begins a desynchronized seated idle routine with
    /// real intermediate prop transitions, and Angel smoothly ascends back off the top edge.
    private func angelSingleDrop(
        prefix: String,
        localT: Double,
        dropX: Double,
        dropY: Double,
        zBase: Double,
        actorSeed: Int
    ) -> [StageActor] {
        var actors: [StageActor] = []
        let flapSprite: CharacterID = (Int(localT * 4.8) % 2 == 0) ? .angelCarry1 : .angelCarry2

        if localT < 1.45 {
            // Smooth descent from above top edge of screen with exact hand-to-shoulder grip
            let p = easeOutCubic(localT / 1.45)
            let blemmiY = lerp(-0.08, dropY, p)
            let gentleSway = sin(localT * 5.0) * 3.0 * (1.0 - p)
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
                scale: 0.92,
                rotationDegrees: gentleSway,
                caption: p > 0.5 ? "uhh." : nil,
                zIndex: zBase
            ))
        } else {
            // Placed at bottom of screen — plays desynchronized natural seated idle with intermediate frames!
            let seatedTime = localT - 1.45
            let placedSprite: CharacterID
            if seatedTime < 0.35 {
                // Brief settle transition from standing to seated rest
                placedSprite = .blemmiSeatedRest
            } else {
                placedSprite = CharacterID.seatedIdleFrame(atTime: seatedTime, actorSeed: actorSeed)
            }

            actors.append(StageActor(
                id: "\(prefix)-blemmi",
                sprite: placedSprite,
                x: dropX,
                y: dropY,
                scale: 0.94,
                caption: seatedTime < 1.1 ? "mhm." : nil,
                zIndex: zBase
            ))

            // Angel smoothly ascends back off top of screen (1.45s - 2.95s)
            if localT < 2.95 {
                let upP = easeInQuad((localT - 1.45) / 1.50)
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

    // MARK: - Dismissal / Exit Choreographies

    private mutating func beginExitChoreography() {
        let blemmiesOnly = stageActors.filter { $0.sprite.kind == .blemmye }
        guard !blemmiesOnly.isEmpty else {
            stageActors.removeAll()
            pokeExtras.removeAll()
            activeExit = nil
            return
        }

        let chosen = preferredExit ?? Self.exitForEpisode(totalDistractionEpisodes)
        activeExit = chosen
        exitElapsed = 0.0
        exitSnapshots = blemmiesOnly.map { actor in
            ExitSnapshotActor(
                id: actor.id,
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

        switch exit {
        case .cartwheelOff:
            // PRESERVED EXACTLY AS-IS: quantized to original 4 Hz (0.25s) crunchy claymation cartwheel!
            let discreteTick = Int(exitElapsed / Self.cartwheelStepSeconds)
            let quantizedElapsed = Double(discreteTick) * Self.cartwheelStepSeconds
            let p = min(1.0, quantizedElapsed / Self.exitDurationSeconds)

            stageActors = exitSnapshots.enumerated().map { idx, snap in
                let targetX = snap.goRight ? 1.18 : -0.18
                let x = lerp(snap.startX, targetX, p)
                let offX = lerp(snap.startOffsetX, 0.0, p)
                let bounce = abs(sin(p * .pi * 5.0)) * 0.045
                let y = min(0.88, snap.startY + p * 0.12) - bounce
                let offY = lerp(snap.startOffsetY, 0.0, p)
                let frameStep = (discreteTick + idx) % 3
                let sprite: CharacterID = (frameStep == 1) ? .blemmiCartwheel2 : .blemmiCartwheel1
                let flipped = (frameStep == 2) ? !snap.goRight : snap.goRight
                return StageActor(
                    id: snap.id,
                    sprite: sprite,
                    x: x,
                    y: y,
                    offsetX: offX,
                    offsetY: offY,
                    scale: snap.startScale,
                    rotationDegrees: 0,
                    isFlipped: flipped,
                    caption: (idx == 0 && p < 0.45) ? "whee." : nil,
                    zIndex: 3.0 + Double(idx) * 0.1,
                    isSnappyStopMotion: true
                )
            }

        case .angelCarryOff:
            // Smooth 16 Hz Angels swooping down to exact shoulder-grip contact, then lifting off top!
            let p = min(1.0, exitElapsed / Self.exitDurationSeconds)
            var actors: [StageActor] = []
            let flap: CharacterID = (Int(exitElapsed * 5.0) % 2 == 0) ? .angelCarry1 : .angelCarry2

            for (idx, snap) in exitSnapshots.enumerated() {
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
                        scale: 1.10,
                        caption: (idx == 0 && downP > 0.5) ? "up." : nil,
                        zIndex: 4.0 + Double(idx) * 0.1
                    ))
                } else {
                    let upP = easeInQuad((p - 0.36) / 0.64)
                    let blemmiY = lerp(snap.startY, -0.18, upP)
                    let blemmiOffY = lerp(snap.startOffsetY, 0.0, upP)
                    let dangleTilt = sin(exitElapsed * 6.0 + Double(idx)) * 4.0
                    actors.append(StageActor(
                        id: snap.id,
                        sprite: .blemmiWatching,
                        x: snap.startX,
                        y: blemmiY,
                        offsetX: snap.startOffsetX,
                        offsetY: blemmiOffY,
                        scale: min(1.0, snap.startScale),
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
                        scale: 1.10,
                        zIndex: 4.0 + Double(idx) * 0.1
                    ))
                }
            }
            stageActors = actors

        case .swallowChain:
            // Smooth 16 Hz chain where Blemmis hop into the eater's chest mouth until one chubby Blemmi hops to corner!
            guard let eater = exitSnapshots.first else {
                stageActors = []
                return
            }
            let p = min(1.0, exitElapsed / Self.exitDurationSeconds)
            let victims = Array(exitSnapshots.dropFirst())
            var actors: [StageActor] = []

            if p < 0.68 {
                let eatPhase = p / 0.68
                let totalVictims = max(1, victims.count)
                let continuousEaten = eatPhase * Double(totalVictims)
                let eatenCount = min(victims.count, Int(continuousEaten))
                let withinVictim = continuousEaten - Double(eatenCount)
                let mouthOpen = eatenCount < victims.count && withinVictim > 0.35

                let eaterScale = min(2.15, eater.startScale + continuousEaten * 0.20)
                actors.append(StageActor(
                    id: eater.id,
                    sprite: mouthOpen ? .blemmiGulp1 : .blemmiGulp2,
                    x: eater.startX,
                    y: eater.startY,
                    offsetX: eater.startOffsetX,
                    offsetY: eater.startOffsetY,
                    scale: eaterScale,
                    caption: mouthOpen ? "glorp." : "mmph.",
                    zIndex: 5.0
                ))

                for (vIdx, victim) in victims.enumerated() {
                    let slotStart = Double(vIdx) / Double(totalVictims)
                    let slotEnd = Double(vIdx + 1) / Double(totalVictims)
                    if eatPhase >= slotEnd { continue }
                    let hopP = easeInOutQuad(max(0.0, min(1.0, (eatPhase - slotStart) / max(0.01, slotEnd - slotStart))))
                    let vx = lerp(victim.startX, eater.startX, hopP)
                    let vy = lerp(victim.startY, eater.startY, hopP)
                    let vOffX = lerp(victim.startOffsetX, eater.startOffsetX, hopP)
                    let vOffY = lerp(victim.startOffsetY, eater.startOffsetY - 10.0 * eaterScale, hopP) - sin(hopP * .pi) * 95.0
                    let vScale = victim.startScale * (1.0 - hopP * 0.70)
                    actors.append(StageActor(
                        id: victim.id,
                        sprite: .blemmiBaby,
                        x: vx,
                        y: vy,
                        offsetX: vOffX,
                        offsetY: vOffY,
                        scale: max(0.20, vScale),
                        rotationDegrees: hopP * 220.0,
                        zIndex: 3.0
                    ))
                }
            } else {
                let returnP = easeInOutQuad((p - 0.68) / 0.32)
                let peakScale = min(2.15, eater.startScale + Double(victims.count) * 0.20)
                let finalScale = max(0.18, peakScale * (1.0 - returnP * 0.86))
                let x = lerp(eater.startX, 0.90, returnP)
                let y = lerp(eater.startY, 0.86, returnP)
                let offX = lerp(eater.startOffsetX, 0.0, returnP)
                let offY = lerp(eater.startOffsetY, 0.0, returnP) - sin(returnP * .pi) * 90.0
                actors.append(StageActor(
                    id: eater.id,
                    sprite: .blemmiGulp2,
                    x: x,
                    y: y,
                    offsetX: offX,
                    offsetY: offY,
                    scale: finalScale,
                    caption: returnP < 0.45 ? "blmp." : nil,
                    zIndex: 5.0
                ))
            }
            stageActors = actors
        }
    }

    // MARK: - Math & Copy Helpers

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
        case .pyramid: return "hup. stack."
        case .budAndCatch: return "yeet."
        case .budAndSwallow: return "lump. glorp."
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

    private func easeInOutQuad(_ t: Double) -> Double {
        let clamped = max(0.0, min(1.0, t))
        return clamped < 0.5 ? 2.0 * clamped * clamped : 1.0 - pow(-2.0 * clamped + 2.0, 2.0) / 2.0
    }
}
