import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm Blemmi hangs out in the corner with real claymation idle animations.
    case calm = 0
    /// 1-3s off-task. Blemmi grabs club & riveted shield and grumbles.
    case warning = 1
    /// 4-10s off-task. Lights dim slightly; the active Blemmi choreography begins over the window.
    case admonition = 2
    /// 11-20s off-task. Choreography intensifies (pyramid builds, catch/swallow escalates, or angels relocate).
    case multiplying = 3
    /// 21s+ off-task. Full siege twilight + maximum antics.
    case siege = 4

    public static func < (lhs: EscalationTier, rhs: EscalationTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Screen dimming opacity (0.0 = clear, up to 0.50 = twilight).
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
        case .pyramid: return "Blemmis stack into a pyramid over the window."
        case .budAndCatch: return "Throws a baby Blemmi, grows, buds off, and plays catch."
        case .budAndSwallow: return "Buds off baby Blemmis and swallows them to grow huge."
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
/// Coordinates are normalized to the visible screen: x in 0...1 (left->right), y in 0...1 (top->bottom).
/// Off-screen values (<0 or >1) are used for angels swooping from top and cartwheels rolling off edges.
public struct StageActor: Identifiable, Equatable, Sendable {
    public let id: String
    public var sprite: CharacterID
    public var x: Double
    public var y: Double
    public var scale: Double
    public var rotationDegrees: Double
    public var isFlipped: Bool
    public var caption: String?
    public var zIndex: Double

    public init(
        id: String,
        sprite: CharacterID,
        x: Double,
        y: Double,
        scale: Double = 1.0,
        rotationDegrees: Double = 0.0,
        isFlipped: Bool = false,
        caption: String? = nil,
        zIndex: Double = 1.0
    ) {
        self.id = id
        self.sprite = sprite
        self.x = x
        self.y = y
        self.scale = scale
        self.rotationDegrees = rotationDegrees
        self.isFlipped = isFlipped
        self.caption = caption
        self.zIndex = zIndex
    }
}

private struct ExitSnapshotActor: Equatable, Sendable {
    let id: String
    let startX: Double
    let startY: Double
    let startScale: Double
    let goRight: Bool
}

/// Deterministic, frame-driven claymation state machine for Blemmi's idle loops,
/// window-blocking scenarios, angel relocations, and dismissal choreographies.
public struct EscalationEngine: Equatable, Sendable {
    public static let maxPokeActors = 8
    /// Calm seconds before rotating idle activity (writing/page-flip -> club-swing -> cup-sip).
    public static let chillActivityRotationSeconds = 16
    /// Duration of each exit choreography before actors finish clearing.
    public static let exitDurationSeconds = 2.75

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
    private var animTick: Int = 0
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

            // Cancel any in-progress exit if user wanders off-task again
            if activeExit != nil {
                activeExit = nil
                exitElapsed = 0
                exitSnapshots.removeAll()
            }

            if distractedStreakSeconds == 0 {
                totalDistractionEpisodes += 1
                scenarioElapsed = 0.0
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

    /// Advances stop-motion / claymation frames and actor positions (typically called at 4 Hz, dt = 0.25s).
    public mutating func stepAnimation(dt: Double = 0.25) {
        animTick += 1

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
                updateCornerIdleFrame()
            }
            return
        }

        if tier == .calm {
            if recoveryMessageSecondsRemaining == 0 {
                updateCornerIdleFrame()
            }
            return
        }

        if tier >= .admonition {
            scenarioElapsed += dt
            rebuildStageActors()
        } else if tier == .warning {
            // Subtle claymation stance swap between watching & pointing while warning
            cornerCharacter = (animTick % 6 == 0) ? .blemmiPointing : .blemmiWatching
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
            sprite: (idx % 2 == 0) ? .blemmiBud2 : .blemmiCharging,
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

    // MARK: - Idle Claymation Loop

    private mutating func updateCornerIdleFrame() {
        let loops = CharacterID.chillIdleLoops
        let activityIndex = (calmStreakSeconds / Self.chillActivityRotationSeconds) % loops.count
        let frames = loops[activityIndex]
        // 2-tick hold (~0.5s per claymation frame) feels intentionally stop-motion and readable
        let frameIdx = (animTick / 2) % frames.count
        cornerCharacter = frames[frameIdx]
    }

    // MARK: - Blocking Scenario Choreographies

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

        // Keep any poked extra Blemmies animating gently too
        let updatedPokes = pokeExtras.enumerated().map { idx, base -> StageActor in
            var copy = base
            let step = (animTick + idx) % 4
            copy.sprite = (step == 0) ? .blemmiPointing : (step == 2 ? .blemmiCharging : .blemmiWatching)
            copy.rotationDegrees = (step % 2 == 0) ? 3.5 : -3.5
            return copy
        }
        actors.append(contentsOf: updatedPokes)
        stageActors = actors
    }

    /// Scenario 1: Blemmies hop in and build a 3-tier Blemmy pyramid over the middle of the window,
    /// then an angel drops an extra onlooker at the bottom of the screen if distraction continues.
    private func buildPyramidActors(t: Double) -> [StageActor] {
        struct Slot {
            let id: String
            let targetX: Double
            let targetY: Double
            let enterAt: Double
            let fromLeft: Bool
            let isApex: Bool
            let z: Double
        }

        let slots: [Slot] = [
            // Base row (3 bracing Blemmis)
            Slot(id: "pyr-b0", targetX: 0.37, targetY: 0.70, enterAt: 0.0, fromLeft: true, isApex: false, z: 1),
            Slot(id: "pyr-b1", targetX: 0.50, targetY: 0.70, enterAt: 0.9, fromLeft: false, isApex: false, z: 1),
            Slot(id: "pyr-b2", targetX: 0.63, targetY: 0.70, enterAt: 1.8, fromLeft: false, isApex: false, z: 1),
            // Middle row (2 bracing Blemmis)
            Slot(id: "pyr-m0", targetX: 0.435, targetY: 0.53, enterAt: 3.0, fromLeft: true, isApex: false, z: 2),
            Slot(id: "pyr-m1", targetX: 0.565, targetY: 0.53, enterAt: 4.0, fromLeft: false, isApex: false, z: 2),
            // Apex Blemmi (pointing / waving club!)
            Slot(id: "pyr-top", targetX: 0.50, targetY: 0.36, enterAt: 5.2, fromLeft: true, isApex: true, z: 3)
        ]

        var result: [StageActor] = []
        for (idx, slot) in slots.enumerated() {
            guard t >= slot.enterAt else { continue }
            let localT = t - slot.enterAt
            let hopDur = 1.0
            let p = min(1.0, localT / hopDur)

            let startX = slot.fromLeft ? 0.08 : 0.92
            let startY = 0.84
            let x = lerp(startX, slot.targetX, p)
            let arcHeight = p < 1.0 ? sin(p * .pi) * 0.20 : 0.0
            let y = lerp(startY, slot.targetY, p) - arcHeight

            let sprite: CharacterID
            let tilt: Double
            let caption: String?
            if p < 1.0 {
                sprite = (animTick % 2 == 0) ? .blemmiCartwheel1 : .blemmiCharging
                tilt = slot.fromLeft ? 10 : -10
                caption = nil
            } else if slot.isApex {
                let beat = (animTick / 2) % 3
                sprite = (beat == 0) ? .blemmiPointing : (beat == 1 ? .blemmiCharging : .blemmiClubSwing)
                tilt = (beat == 0) ? -4 : (beat == 1 ? 4 : 0)
                caption = "hup. stack."
            } else {
                // Real subtle claymation bracing shifts
                let shift = (animTick + idx) % 4
                sprite = .blemmiBrace
                tilt = (shift == 0) ? -2.5 : (shift == 2 ? 2.5 : 0)
                caption = (idx == 1 && t < 5.2) ? "oof." : nil
            }

            result.append(StageActor(
                id: slot.id,
                sprite: sprite,
                x: x,
                y: y,
                scale: slot.isApex ? 1.04 : 0.98,
                rotationDegrees: tilt,
                isFlipped: !slot.fromLeft && slot.isApex && (animTick / 4) % 2 == 1,
                caption: caption,
                zIndex: slot.z
            ))
        }

        // After pyramid is built (t >= 7.5s), an Angel drops a Blemmi onlooker along the bottom!
        if t >= 7.5 {
            result.append(contentsOf: angelSingleDrop(
                prefix: "pyr-angel",
                localT: t - 7.5,
                dropX: 0.24,
                dropY: 0.85,
                zBase: 5.0
            ))
        }
        return result
    }

    /// Scenario 2: One Blemmi throws a Baby Blemmi onto the window -> baby grows ->
    /// buds off a second Blemmi -> buds off a third Baby Blemmi -> tosses it back and forth in catch!
    private func buildBudAndCatchActors(t: Double) -> [StageActor] {
        var result: [StageActor] = []

        // Phase 0 (0.0 - 1.5s): Original thrower at left tosses Baby Blemmi onto window
        if t < 1.75 {
            let p = min(1.0, t / 1.4)
            let throwerSprite: CharacterID = (t < 0.9) ? .blemmiThrow : .blemmiWatching
            result.append(StageActor(
                id: "catch-launcher",
                sprite: throwerSprite,
                x: 0.14,
                y: 0.62,
                scale: 0.96,
                caption: t < 0.9 ? "yeet." : nil,
                zIndex: 1
            ))
            let bx = lerp(0.18, 0.35, p)
            let by = lerp(0.56, 0.58, p) - sin(p * .pi) * 0.26
            result.append(StageActor(
                id: "catch-left",
                sprite: .blemmiBaby,
                x: bx,
                y: by,
                scale: 0.46,
                rotationDegrees: p * 360.0,
                caption: "wee!",
                zIndex: 3
            ))
            return result
        }

        // Phase 1 (1.75 - 3.25s): Baby lands at 0.35 and grows in claymation pops to full size
        if t < 3.25 {
            let p = (t - 1.75) / 1.5
            let steppedScale = p < 0.33 ? 0.52 : (p < 0.66 ? 0.78 : 1.0)
            let sprite: CharacterID = p < 0.66 ? .blemmiBaby : .blemmiWatching
            result.append(StageActor(
                id: "catch-left",
                sprite: sprite,
                x: 0.35,
                y: 0.58,
                scale: steppedScale,
                caption: p < 0.66 ? "buh..." : "hrrm.",
                zIndex: 2
            ))
            return result
        }

        // Phase 2 (3.25 - 5.5s): Left Blemmi buds off a second Blemmi that hops right and grows up
        if t < 5.5 {
            let localT = t - 3.25
            let leftSprite: CharacterID = localT < 0.75 ? .blemmiBud1 : (localT < 1.35 ? .blemmiBud2 : .blemmiWatching)
            result.append(StageActor(
                id: "catch-left",
                sprite: leftSprite,
                x: 0.35,
                y: 0.58,
                scale: 1.0,
                caption: localT < 1.2 ? "bloop." : nil,
                zIndex: 2
            ))

            if localT >= 0.9 {
                let hp = min(1.0, (localT - 0.9) / 1.25)
                let rx = lerp(0.43, 0.66, hp)
                let ry = 0.58 - sin(hp * .pi) * 0.14
                let rScale = hp < 0.5 ? 0.52 : (hp < 0.85 ? 0.78 : 1.0)
                let rSprite: CharacterID = hp < 0.85 ? .blemmiBaby : .blemmiBrace
                result.append(StageActor(
                    id: "catch-right",
                    sprite: rSprite,
                    x: rx,
                    y: ry,
                    scale: rScale,
                    isFlipped: true,
                    caption: hp >= 0.85 ? "hup." : "meep.",
                    zIndex: 2
                ))
            }
            return result
        }

        // Phase 3 (5.5 - 7.0s): Left Blemmi buds off the third Baby Blemmi to toss!
        if t < 7.0 {
            let localT = t - 5.5
            let leftSprite: CharacterID = localT < 0.7 ? .blemmiBud1 : .blemmiBud2
            result.append(StageActor(
                id: "catch-left",
                sprite: leftSprite,
                x: 0.34,
                y: 0.58,
                scale: 1.0,
                caption: "pop. ball.",
                zIndex: 2
            ))
            result.append(StageActor(
                id: "catch-right",
                sprite: .blemmiBrace,
                x: 0.66,
                y: 0.58,
                scale: 1.0,
                isFlipped: true,
                caption: "catch!",
                zIndex: 2
            ))
            if localT >= 0.75 {
                result.append(StageActor(
                    id: "catch-baby",
                    sprite: .blemmiBaby,
                    x: 0.42,
                    y: 0.52,
                    scale: 0.46,
                    caption: "blp.",
                    zIndex: 4
                ))
            }
            return result
        }

        // Phase 4 (7.0s+): Continuous back-and-forth game of catch!
        let catchT = t - 7.0
        let tossDuration = 1.75
        let tossIndex = Int(catchT / tossDuration)
        let p = (catchT.truncatingRemainder(dividingBy: tossDuration)) / tossDuration
        let goingRight = (tossIndex % 2 == 0)

        let leftSprite: CharacterID
        let rightSprite: CharacterID
        if goingRight {
            leftSprite = p < 0.45 ? .blemmiThrow : .blemmiWatching
            rightSprite = p > 0.65 ? .blemmiBrace : .blemmiWatching
        } else {
            rightSprite = p < 0.45 ? .blemmiThrow : .blemmiWatching
            leftSprite = p > 0.65 ? .blemmiBrace : .blemmiWatching
        }

        result.append(StageActor(
            id: "catch-left",
            sprite: leftSprite,
            x: 0.32,
            y: 0.58,
            scale: 1.0,
            caption: (goingRight && p < 0.35) ? "hup!" : nil,
            zIndex: 2
        ))
        result.append(StageActor(
            id: "catch-right",
            sprite: rightSprite,
            x: 0.68,
            y: 0.58,
            scale: 1.0,
            isFlipped: true,
            caption: (!goingRight && p < 0.35) ? "yeet!" : nil,
            zIndex: 2
        ))

        let startX = goingRight ? 0.36 : 0.64
        let endX = goingRight ? 0.64 : 0.36
        let bx = lerp(startX, endX, p)
        let by = 0.54 - sin(p * .pi) * 0.28
        let spin = (goingRight ? 1.0 : -1.0) * p * 360.0

        result.append(StageActor(
            id: "catch-baby",
            sprite: .blemmiBaby,
            x: bx,
            y: by,
            scale: 0.48,
            rotationDegrees: spin,
            caption: (p > 0.35 && p < 0.65) ? "wee!" : nil,
            zIndex: 4
        ))

        return result
    }

    /// Scenario 3: A Blemmi throws a Baby Blemmi into the middle of the window -> grows ->
    /// repeatedly buds off baby Blemmis and swallows them whole, growing larger and larger!
    private func buildBudAndSwallowActors(t: Double) -> [StageActor] {
        var result: [StageActor] = []

        // Phase 0 (0.0 - 1.5s): Throw baby into exact center of window
        if t < 1.5 {
            let p = min(1.0, t / 1.35)
            result.append(StageActor(
                id: "swallow-launcher",
                sprite: t < 0.85 ? .blemmiThrow : .blemmiWatching,
                x: 0.16,
                y: 0.58,
                scale: 0.94,
                caption: t < 0.85 ? "toss." : nil,
                zIndex: 1
            ))
            let bx = lerp(0.20, 0.50, p)
            let by = lerp(0.56, 0.52, p) - sin(p * .pi) * 0.24
            result.append(StageActor(
                id: "swallow-center",
                sprite: .blemmiBaby,
                x: bx,
                y: by,
                scale: 0.48,
                rotationDegrees: p * 360.0,
                caption: "meep!",
                zIndex: 3
            ))
            return result
        }

        // Phase 1 (1.5 - 2.75s): Baby grows to normal size in the middle of the window
        if t < 2.75 {
            let p = (t - 1.5) / 1.25
            let scale = p < 0.5 ? 0.68 : 1.0
            result.append(StageActor(
                id: "swallow-center",
                sprite: p < 0.5 ? .blemmiBaby : .blemmiWatching,
                x: 0.50,
                y: 0.52,
                scale: scale,
                caption: "hmm.",
                zIndex: 2
            ))
            return result
        }

        // Phase 2 (2.75s+): Repeating bud -> pop -> open wide -> gulp -> grow huge!
        let loopT = t - 2.75
        let cycleDuration = 3.25
        let completedGulps = min(6, Int(loopT / cycleDuration))
        let phase = loopT.truncatingRemainder(dividingBy: cycleDuration)
        let budRight = (completedGulps % 2 == 0)

        let baseScale = 1.0 + Double(completedGulps) * 0.28
        let centerSprite: CharacterID
        let currentScale: Double
        var centerCaption: String? = nil

        if phase < 0.75 {
            // Budding out of torso
            centerSprite = .blemmiBud1
            currentScale = baseScale
            centerCaption = "bloop."
        } else if phase < 1.50 {
            // Baby pops loose to the side
            centerSprite = .blemmiBud2
            currentScale = baseScale
            let popP = (phase - 0.75) / 0.75
            let offsetX = (budRight ? 1.0 : -1.0) * (0.08 + 0.08 * popP + Double(completedGulps) * 0.012)
            result.append(StageActor(
                id: "swallow-snack",
                sprite: .blemmiBaby,
                x: 0.50 + offsetX,
                y: 0.52 - sin(popP * .pi) * 0.09,
                scale: 0.48,
                caption: "buh?",
                zIndex: 4
            ))
        } else if phase < 2.25 {
            // Mouth opens wide and baby flies straight in!
            centerSprite = .blemmiGulp1
            currentScale = baseScale
            centerCaption = "aaaah."
            let eatP = (phase - 1.50) / 0.75
            let startX = 0.50 + (budRight ? 1.0 : -1.0) * (0.16 + Double(completedGulps) * 0.012)
            let bx = lerp(startX, 0.50, eatP)
            let by = 0.52 - sin(eatP * .pi) * 0.08
            let bScale = max(0.18, 0.48 * (1.0 - eatP * 0.65))
            result.append(StageActor(
                id: "swallow-snack",
                sprite: .blemmiBaby,
                x: bx,
                y: by,
                scale: bScale,
                rotationDegrees: eatP * 180,
                zIndex: 4
            ))
        } else {
            // Gulped! Swells bigger!
            centerSprite = .blemmiGulp2
            let nextScale = min(2.75, 1.0 + Double(completedGulps + 1) * 0.28)
            currentScale = nextScale
            centerCaption = completedGulps >= 3 ? "HUGE." : "glorp."
        }

        result.append(StageActor(
            id: "swallow-center",
            sprite: centerSprite,
            x: 0.50,
            y: 0.52,
            scale: currentScale,
            isFlipped: !budRight && (phase < 1.5),
            caption: centerCaption,
            zIndex: 2
        ))

        return result
    }

    /// Scenario 4: Angel descends from top of screen clutching a Blemmi and sets it down
    /// to sit along the bottom of the screen, repeating to fill the bottom edge.
    private func buildAngelDropActors(t: Double) -> [StageActor] {
        let dropSlots: [Double] = [0.22, 0.38, 0.54, 0.70, 0.14]
        let cycleDuration = 3.75
        var result: [StageActor] = []

        for (idx, dropX) in dropSlots.enumerated() {
            let startAt = Double(idx) * cycleDuration
            guard t >= startAt else { break }
            let localT = t - startAt
            result.append(contentsOf: angelSingleDrop(
                prefix: "angel-drop-\(idx)",
                localT: localT,
                dropX: dropX,
                dropY: 0.84,
                zBase: 2.0 + Double(idx) * 0.2
            ))
        }
        return result
    }

    /// Reusable helper: Angel swoops down from top of screen with a Blemmi, sets it at (dropX, dropY),
    /// then flies back up off the top edge while the placed Blemmi does natural in-place animations.
    private func angelSingleDrop(
        prefix: String,
        localT: Double,
        dropX: Double,
        dropY: Double,
        zBase: Double
    ) -> [StageActor] {
        var actors: [StageActor] = []
        let flapSprite: CharacterID = (animTick % 2 == 0) ? .angelCarry1 : .angelCarry2

        if localT < 1.5 {
            // Descending from top of screen carrying Blemmi beneath hands
            let p = localT / 1.5
            let angelY = lerp(-0.16, dropY - 0.15, p)
            let blemmiY = angelY + 0.15
            actors.append(StageActor(
                id: "\(prefix)-angel",
                sprite: flapSprite,
                x: dropX,
                y: angelY,
                scale: 1.08,
                caption: p > 0.35 && p < 0.85 ? "down yon." : nil,
                zIndex: zBase + 1.0
            ))
            actors.append(StageActor(
                id: "\(prefix)-blemmi",
                sprite: .blemmiWatching,
                x: dropX,
                y: blemmiY,
                scale: 0.92,
                rotationDegrees: (animTick % 2 == 0) ? 4 : -4,
                caption: p > 0.5 ? "uhh." : nil,
                zIndex: zBase
            ))
        } else {
            // Placed at bottom of screen — plays natural real-frame animations!
            let beat = (animTick / 2) % 4
            let placedSprite: CharacterID
            switch beat {
            case 0: placedSprite = .blemmiWorking
            case 1: placedSprite = .blemmiWorkingFlip
            case 2: placedSprite = .blemmiTwirling
            default: placedSprite = .blemmiClubSwing
            }
            actors.append(StageActor(
                id: "\(prefix)-blemmi",
                sprite: placedSprite,
                x: dropX,
                y: dropY,
                scale: 0.94,
                caption: localT < 2.6 ? "mhm." : nil,
                zIndex: zBase
            ))

            // Angel ascends back off top of screen (1.5s - 3.0s)
            if localT < 3.0 {
                let upP = (localT - 1.5) / 1.5
                let angelY = lerp(dropY - 0.15, -0.18, upP)
                actors.append(StageActor(
                    id: "\(prefix)-angel",
                    sprite: flapSprite,
                    x: dropX,
                    y: angelY,
                    scale: 1.08,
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
                startScale: actor.scale,
                goRight: actor.x >= 0.50
            )
        }
        rebuildExitActors()
    }

    private mutating func rebuildExitActors() {
        guard let exit = activeExit else { return }
        let p = min(1.0, exitElapsed / Self.exitDurationSeconds)

        switch exit {
        case .cartwheelOff:
            // Every Blemmi cartwheels off the nearest left or right screen edge using real cartwheel frames!
            stageActors = exitSnapshots.enumerated().map { idx, snap in
                let targetX = snap.goRight ? 1.18 : -0.18
                let x = lerp(snap.startX, targetX, p)
                let bounce = abs(sin(p * .pi * 5.0)) * 0.045
                let y = min(0.88, snap.startY + p * 0.12) - bounce
                let frameStep = (animTick + idx) % 3
                let sprite: CharacterID = (frameStep == 1) ? .blemmiCartwheel2 : .blemmiCartwheel1
                let flipped = (frameStep == 2) ? !snap.goRight : snap.goRight
                return StageActor(
                    id: snap.id,
                    sprite: sprite,
                    x: x,
                    y: y,
                    scale: snap.startScale,
                    rotationDegrees: 0,
                    isFlipped: flipped,
                    caption: (idx == 0 && p < 0.45) ? "whee." : nil,
                    zIndex: 3.0 + Double(idx) * 0.1
                )
            }

        case .angelCarryOff:
            // High Gothic Angels swoop down from the top, grasp each Blemmi, and fly them off the top!
            var actors: [StageActor] = []
            let flap: CharacterID = (animTick % 2 == 0) ? .angelCarry1 : .angelCarry2
            for (idx, snap) in exitSnapshots.enumerated() {
                if p < 0.36 {
                    // Angels swooping down to each Blemmi
                    let downP = p / 0.36
                    let angelY = lerp(-0.16, snap.startY - 0.14, downP)
                    actors.append(StageActor(
                        id: snap.id,
                        sprite: .blemmiWatching,
                        x: snap.startX,
                        y: snap.startY,
                        scale: snap.startScale,
                        zIndex: 2.0
                    ))
                    actors.append(StageActor(
                        id: "exit-angel-\(idx)",
                        sprite: flap,
                        x: snap.startX,
                        y: angelY,
                        scale: 1.04,
                        caption: (idx == 0 && downP > 0.5) ? "up." : nil,
                        zIndex: 4.0 + Double(idx) * 0.1
                    ))
                } else {
                    // Lifting Blemmi straight up off the top edge!
                    let upP = (p - 0.36) / 0.64
                    let blemmiY = lerp(snap.startY, -0.16, upP)
                    let angelY = blemmiY - 0.14
                    actors.append(StageActor(
                        id: snap.id,
                        sprite: .blemmiBaby,
                        x: snap.startX,
                        y: blemmiY,
                        scale: min(1.0, snap.startScale),
                        rotationDegrees: (animTick % 2 == 0) ? 5 : -5,
                        caption: (idx == 0 && upP < 0.5) ? "aloft." : nil,
                        zIndex: 2.0
                    ))
                    actors.append(StageActor(
                        id: "exit-angel-\(idx)",
                        sprite: flap,
                        x: snap.startX,
                        y: angelY,
                        scale: 1.04,
                        zIndex: 4.0 + Double(idx) * 0.1
                    ))
                }
            }
            stageActors = actors

        case .swallowChain:
            // Blemmies hop into the last one and swallow each other until just the original corner one remains!
            guard let eater = exitSnapshots.first else {
                stageActors = []
                return
            }
            let victims = Array(exitSnapshots.dropFirst())
            var actors: [StageActor] = []

            if p < 0.68 {
                let eatPhase = p / 0.68
                let totalVictims = max(1, victims.count)
                let eatenCount = min(victims.count, Int(eatPhase * Double(totalVictims)))
                let mouthOpen = (animTick % 2 == 0) && eatenCount < victims.count

                let eaterScale = min(2.1, eater.startScale + Double(eatenCount) * 0.22)
                actors.append(StageActor(
                    id: eater.id,
                    sprite: mouthOpen ? .blemmiGulp1 : .blemmiGulp2,
                    x: eater.startX,
                    y: eater.startY,
                    scale: eaterScale,
                    caption: mouthOpen ? "glorp." : "mmph.",
                    zIndex: 5.0
                ))

                for (vIdx, victim) in victims.enumerated() {
                    let slotStart = Double(vIdx) / Double(totalVictims)
                    let slotEnd = Double(vIdx + 1) / Double(totalVictims)
                    if eatPhase >= slotEnd {
                        continue // Already swallowed!
                    }
                    let hopP = max(0.0, min(1.0, (eatPhase - slotStart) / max(0.01, slotEnd - slotStart)))
                    let vx = lerp(victim.startX, eater.startX, hopP)
                    let vy = lerp(victim.startY, eater.startY, hopP) - sin(hopP * .pi) * 0.14
                    let vScale = victim.startScale * (1.0 - hopP * 0.65)
                    actors.append(StageActor(
                        id: victim.id,
                        sprite: .blemmiBaby,
                        x: vx,
                        y: vy,
                        scale: max(0.22, vScale),
                        rotationDegrees: hopP * 180,
                        zIndex: 3.0
                    ))
                }
            } else {
                // Final chubby Blemmi hops back into the original corner Blemmi and merges!
                let returnP = (p - 0.68) / 0.32
                let finalScale = max(0.2, (eater.startScale + Double(victims.count) * 0.18) * (1.0 - returnP * 0.85))
                let x = lerp(eater.startX, 0.90, returnP)
                let y = lerp(eater.startY, 0.86, returnP) - sin(returnP * .pi) * 0.12
                actors.append(StageActor(
                    id: eater.id,
                    sprite: .blemmiGulp2,
                    x: x,
                    y: y,
                    scale: finalScale,
                    caption: returnP < 0.5 ? "blmp." : nil,
                    zIndex: 5.0
                ))
            }
            stageActors = actors
        }
    }

    // MARK: - Helpers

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
        case .budAndSwallow: return "bloop. glorp."
        case .angelDrop: return "aloft."
        }
    }

    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * max(0.0, min(1.0, t))
    }
}
