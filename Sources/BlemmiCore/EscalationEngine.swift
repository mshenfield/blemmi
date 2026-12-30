import Foundation

/// Escalation tiers when the user lingers on a distracting app or website.
public enum EscalationTier: Int, Codable, Comparable, Sendable {
    /// On-task. Calm Blemmi hangs out in the corner (writing, spinning club, sipping cup).
    case calm = 0
    /// 1-4s off-task. Blemmi grabs club & medieval shield and grumbles.
    case warning = 1
    /// 5-11s off-task. Candle-snuffer Blemmi dims the lights; pointing Blemmi & Gargoyle arrive.
    case admonition = 2
    /// 12-21s off-task. Blemmyes multiply across the screen with medieval monsters.
    case multiplying = 3
    /// 22s+ off-task. Full Bestiary Siege: heavy twilight + crowded monster chorus.
    case siege = 4

    public static func < (lhs: EscalationTier, rhs: EscalationTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Screen dimming opacity (0.0 = clear, up to 0.58 = heavy twilight).
    public var dimOpacity: Double {
        switch self {
        case .calm: return 0.0
        case .warning: return 0.0
        case .admonition: return 0.24
        case .multiplying: return 0.42
        case .siege: return 0.58
        }
    }

    /// Target number of extra spawned figures on screen (excluding the corner Blemmi).
    public var baseSwarmCount: Int {
        switch self {
        case .calm: return 0
        case .warning: return 0
        case .admonition: return 1
        case .multiplying: return 4
        case .siege: return 9
        }
    }
}

/// A spawned medieval admonisher floating on screen at normalized coordinates (0.12...0.88).
public struct SpawnedFigure: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let character: CharacterID
    public let normalizedX: Double
    public let normalizedY: Double
    public let scale: Double
    public let tiltDegrees: Double
    public let caption: String
    public let isFlipped: Bool

    public init(
        id: UUID = UUID(),
        character: CharacterID,
        normalizedX: Double,
        normalizedY: Double,
        scale: Double,
        tiltDegrees: Double,
        caption: String,
        isFlipped: Bool
    ) {
        self.id = id
        self.character = character
        self.normalizedX = normalizedX
        self.normalizedY = normalizedY
        self.scale = scale
        self.tiltDegrees = tiltDegrees
        self.caption = caption
        self.isFlipped = isFlipped
    }
}

/// Deterministic, testable state machine driving Blemmi's chill idle loop and escalating monster blocking.
public struct EscalationEngine: Equatable, Sendable {
    public static let maxSwarmFigures = 14
    /// How many calm on-task seconds before Blemmi switches chill idle pose (writing -> spinning club -> sipping cup).
    public static let chillPoseRotationSeconds = 20

    public private(set) var tier: EscalationTier = .calm
    public private(set) var distractedStreakSeconds: Int = 0
    public private(set) var calmStreakSeconds: Int = 0
    public private(set) var cornerCharacter: CharacterID = .blemmiWorking
    public private(set) var cornerMessage: String? = nil
    public private(set) var activeReason: DistractionReason? = nil
    public private(set) var spawnedFigures: [SpawnedFigure] = []
    public private(set) var totalDistractionEpisodes: Int = 0

    private var stepSeed: Int = 0
    private var bonusPokeSpawns: Int = 0
    private var recoveryMessageSecondsRemaining: Int = 0

    public init() {}

    /// Advances the state machine by 1 second given the latest evaluation result.
    /// Returns true if a new escalation sound/cue should fire on this tick.
    @discardableResult
    public mutating func tick(evaluation: EvaluationResult) -> Bool {
        stepSeed += 1

        switch evaluation {
        case .allowed:
            let wasDistracted = tier != .calm
            distractedStreakSeconds = 0
            bonusPokeSpawns = 0
            activeReason = nil
            spawnedFigures.removeAll()
            tier = .calm

            if wasDistracted {
                calmStreakSeconds = 0
                cornerCharacter = .blemmiDone
                cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.returnToTask, seed: stepSeed)
                recoveryMessageSecondsRemaining = 3
            } else if recoveryMessageSecondsRemaining > 0 {
                recoveryMessageSecondsRemaining -= 1
                if recoveryMessageSecondsRemaining == 0 {
                    cornerCharacter = currentChillPose()
                    cornerMessage = nil
                }
            } else {
                calmStreakSeconds += 1
                cornerCharacter = currentChillPose()
            }
            return false

        case .distracted(let reason):
            recoveryMessageSecondsRemaining = 0
            calmStreakSeconds = 0
            if distractedStreakSeconds == 0 {
                totalDistractionEpisodes += 1
            }
            distractedStreakSeconds += 1
            activeReason = reason

            let previousTier = tier
            let newTier = Self.tier(forDistractedSeconds: distractedStreakSeconds)
            tier = newTier

            switch newTier {
            case .calm:
                cornerCharacter = currentChillPose()
            case .warning:
                cornerCharacter = .blemmiWatching
                if previousTier == .calm || distractedStreakSeconds == 3 {
                    cornerMessage = warningLine(for: reason)
                }
            case .admonition:
                cornerCharacter = .blemmiTorch
                if previousTier < .admonition {
                    cornerMessage = AdmonitionLines.pick(from: CharacterID.blemmiTorch.quips, seed: stepSeed)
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

            let targetCount = min(Self.maxSwarmFigures, desiredSwarmCount(for: newTier, seconds: distractedStreakSeconds) + bonusPokeSpawns)
            var spawnedNew = false
            while spawnedFigures.count < targetCount {
                spawnedFigures.append(makeFigure(index: spawnedFigures.count, tier: newTier))
                spawnedNew = true
            }

            return (newTier > previousTier) || spawnedNew
        }
    }

    /// Clicking/poking a spawned figure multiplies Blemmi immediately.
    @discardableResult
    public mutating func pokeFigure() -> SpawnedFigure? {
        guard tier >= .warning else { return nil }
        guard spawnedFigures.count < Self.maxSwarmFigures else {
            cornerMessage = "full."
            return nil
        }
        stepSeed += 7
        bonusPokeSpawns += 1
        let figure = makeFigure(
            index: spawnedFigures.count,
            tier: max(tier, .admonition),
            overrideCharacter: (bonusPokeSpawns % 2 == 0) ? .blemmiPointing : .blemmiCharging,
            overrideCaption: AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed)
        )
        spawnedFigures.append(figure)
        cornerCharacter = .blemmiCharging
        cornerMessage = AdmonitionLines.pick(from: AdmonitionLines.pokeMultiply, seed: stepSeed + 1)
        return figure
    }

    /// Resets the engine completely (e.g. session stopped).
    public mutating func reset() {
        tier = .calm
        distractedStreakSeconds = 0
        calmStreakSeconds = 0
        cornerCharacter = .blemmiWorking
        cornerMessage = nil
        activeReason = nil
        spawnedFigures.removeAll()
        bonusPokeSpawns = 0
        recoveryMessageSecondsRemaining = 0
    }

    public static func tier(forDistractedSeconds seconds: Int) -> EscalationTier {
        switch seconds {
        case ...0: return .calm
        case 1...4: return .warning
        case 5...11: return .admonition
        case 12...21: return .multiplying
        default: return .siege
        }
    }

    private func currentChillPose() -> CharacterID {
        let poses = CharacterID.chillIdlePoses
        let slot = (calmStreakSeconds / Self.chillPoseRotationSeconds) % poses.count
        return poses[slot]
    }

    private func desiredSwarmCount(for tier: EscalationTier, seconds: Int) -> Int {
        switch tier {
        case .calm, .warning:
            return 0
        case .admonition:
            return seconds >= 8 ? 2 : 1
        case .multiplying:
            let extra = (seconds - 12) / 3
            return min(6, 3 + max(0, extra))
        case .siege:
            let extra = (seconds - 22) / 3
            return min(Self.maxSwarmFigures, 7 + max(0, extra))
        }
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

    private func makeFigure(
        index: Int,
        tier: EscalationTier,
        overrideCharacter: CharacterID? = nil,
        overrideCaption: String? = nil
    ) -> SpawnedFigure {
        let character: CharacterID
        if let overrideCharacter {
            character = overrideCharacter
        } else if index == 0 {
            character = .blemmiPointing
        } else if index == 1 {
            character = .gargoyle
        } else if index == 2 {
            character = .blemmiCharging
        } else {
            let pool = CharacterID.admonisherPool
            character = pool[abs(stepSeed * 3 + index * 5) % pool.count]
        }

        let goldenX = Double((index * 37 + stepSeed * 13) % 100) / 100.0
        let goldenY = Double((index * 53 + stepSeed * 17) % 100) / 100.0
        let x = 0.12 + goldenX * 0.76
        let y = 0.14 + goldenY * 0.70

        let baseScale = tier >= .siege ? 1.05 : 0.95
        let variance = Double(((index * 19 + stepSeed) % 25)) / 100.0
        let scale = baseScale + variance - 0.10
        let tilt = Double(((index * 11 + stepSeed) % 15) - 7)
        let caption = overrideCaption ?? AdmonitionLines.pick(from: character.quips, seed: stepSeed + index)
        let isFlipped = (index + stepSeed) % 3 == 0

        return SpawnedFigure(
            character: character,
            normalizedX: x,
            normalizedY: y,
            scale: scale,
            tiltDegrees: tilt,
            caption: caption,
            isFlipped: isFlipped
        )
    }
}
