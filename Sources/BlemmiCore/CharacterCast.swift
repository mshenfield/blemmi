import Foundation

/// Category of illustrated figure in Blemmi's High Gothic cast.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case angel
}

/// Every illustrated animation frame in Blemmi's cast (Blemmye + carrier Angel).
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    // Seated idle activities & intermediate prop-pickup/put-down transition frames
    case blemmiSeatedRest = "blemmi_seated_rest"
    case blemmiReachScroll = "blemmi_reach_scroll"
    case blemmiWorking = "blemmi_working"
    case blemmiWorkingFlip = "blemmi_working_flip"
    case blemmiReachClub = "blemmi_reach_club"
    case blemmiTwirling = "blemmi_twirling"
    case blemmiClubSwing = "blemmi_club_swing"
    case blemmiReachCup = "blemmi_reach_cup"
    case blemmiCup = "blemmi_cup"
    case blemmiCupSip = "blemmi_cup_sip"
    case blemmiDone = "blemmi_done"

    // Blocking & choreographed scenario frames (including 3-stage organic tumor budding)
    case blemmiWatching = "blemmi_watching"
    case blemmiPointing = "blemmi_pointing"
    case blemmiTorch = "blemmi_torch"
    case blemmiCharging = "blemmi_charging"
    case blemmiBaby = "blemmi_baby"
    case blemmiBudLump = "blemmi_bud_lump"
    case blemmiBud1 = "blemmi_bud_1"
    case blemmiBud2 = "blemmi_bud_2"
    case blemmiGulp1 = "blemmi_gulp_1"
    case blemmiGulp2 = "blemmi_gulp_2"
    case blemmiCartwheel1 = "blemmi_cartwheel_1"
    case blemmiCartwheel2 = "blemmi_cartwheel_2"
    case blemmiThrow = "blemmi_throw"
    case blemmiBrace = "blemmi_brace"

    // High Gothic carrier Angel (swoops from top of screen to move / carry Blemmis)
    case angelCarry1 = "angel_carry_1"
    case angelCarry2 = "angel_carry_2"

    public var id: String { rawValue }

    /// Bundled PNG filename without extension.
    public var spriteName: String { rawValue }

    public var kind: CharacterKind {
        switch self {
        case .angelCarry1, .angelCarry2:
            return .angel
        default:
            return .blemmye
        }
    }

    public var displayName: String {
        switch self {
        case .blemmiSeatedRest: return "Blemmi (Resting)"
        case .blemmiReachScroll: return "Blemmi (Scroll Reach)"
        case .blemmiWorking: return "Blemmi (Writing)"
        case .blemmiWorkingFlip: return "Blemmi (Page Flip)"
        case .blemmiReachClub: return "Blemmi (Club Reach)"
        case .blemmiTwirling: return "Blemmi (Club Twirl)"
        case .blemmiClubSwing: return "Blemmi (Club Swing)"
        case .blemmiReachCup: return "Blemmi (Cup Reach)"
        case .blemmiCup: return "Blemmi (Warm Cup)"
        case .blemmiCupSip: return "Blemmi (Sipping)"
        case .blemmiDone: return "Blemmi (Done)"
        case .blemmiWatching: return "Blemmi (Watching)"
        case .blemmiPointing: return "Blemmi (Pointing)"
        case .blemmiTorch: return "Blemmi (Lights Out)"
        case .blemmiCharging: return "Blemmi (Charging)"
        case .blemmiBaby: return "Baby Blemmi"
        case .blemmiBudLump: return "Blemmi (Growing Lump)"
        case .blemmiBud1: return "Blemmi (Emerging Face)"
        case .blemmiBud2: return "Blemmi (Pinch-Off)"
        case .blemmiGulp1: return "Blemmi (Wide Open)"
        case .blemmiGulp2: return "Blemmi (Swallowed)"
        case .blemmiCartwheel1: return "Blemmi (Cartwheel)"
        case .blemmiCartwheel2: return "Blemmi (Handstand)"
        case .blemmiThrow: return "Blemmi (Tossing)"
        case .blemmiBrace: return "Blemmi (Pyramid Base)"
        case .angelCarry1: return "Carrier Angel (Wings Up)"
        case .angelCarry2: return "Carrier Angel (Wings Down)"
        }
    }

    /// Concise description for the Cast & Help gallery.
    public var note: String {
        switch self {
        case .blemmiSeatedRest:
            return "Pauses between tasks with scroll, club, and cup nearby."
        case .blemmiReachScroll, .blemmiWorking, .blemmiWorkingFlip:
            return "Picks up scroll, writes, and flips parchment pages."
        case .blemmiReachClub, .blemmiTwirling, .blemmiClubSwing:
            return "Picks up club and casually swings it."
        case .blemmiReachCup, .blemmiCup, .blemmiCupSip:
            return "Reaches for its warm clay cup and takes a sip."
        case .blemmiDone:
            return "Laurel sprig when you return."
        case .blemmiWatching:
            return "Club and riveted shield. Watching."
        case .blemmiPointing:
            return "Points back toward your task."
        case .blemmiTorch:
            return "Candle-snuffer. Dims the lights."
        case .blemmiCharging:
            return "Club raised. Calls the others."
        case .blemmiBaby:
            return "Thrown onto your window, buds, or played catch with."
        case .blemmiBudLump, .blemmiBud1, .blemmiBud2:
            return "Grows an organic lump on its side that turns into a baby Blemmi."
        case .blemmiGulp1, .blemmiGulp2:
            return "Swallows baby Blemmis and swells huge."
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return "Cartwheels off screen when you get back to work."
        case .blemmiThrow:
            return "Tosses a baby Blemmi across the window."
        case .blemmiBrace:
            return "Holds up the Blemmi pyramid shoulder-to-shoulder."
        case .angelCarry1, .angelCarry2:
            return "Swoops from the top of the screen to relocate or carry Blemmis away."
        }
    }

    /// Complete continuous seated idle timeline with real intermediate pick-up / put-down frames
    /// so Blemmi never magically teleports props between reading, club swinging, and sipping.
    public static let seatedIdleSequence: [(sprite: CharacterID, duration: Double)] = [
        // Activity 1: Reading & flipping scroll pages
        (.blemmiWorking, 1.3),
        (.blemmiWorkingFlip, 0.55),
        (.blemmiWorking, 1.4),
        (.blemmiWorkingFlip, 0.55),
        (.blemmiWorking, 1.1),
        // Transition: set scroll down -> neutral rest -> reach for club
        (.blemmiReachScroll, 0.45),
        (.blemmiSeatedRest, 0.65),
        (.blemmiReachClub, 0.45),
        // Activity 2: Twirling & swinging club
        (.blemmiTwirling, 0.85),
        (.blemmiClubSwing, 0.65),
        (.blemmiTwirling, 0.85),
        (.blemmiClubSwing, 0.65),
        (.blemmiTwirling, 0.75),
        // Transition: set club down -> neutral rest -> reach for warm cup
        (.blemmiReachClub, 0.45),
        (.blemmiSeatedRest, 0.65),
        (.blemmiReachCup, 0.45),
        // Activity 3: Sipping warm clay cup
        (.blemmiCup, 1.1),
        (.blemmiCupSip, 0.9),
        (.blemmiCup, 1.1),
        (.blemmiCupSip, 0.85),
        (.blemmiCup, 0.85),
        // Transition: set cup down -> neutral rest -> reach for scroll
        (.blemmiReachCup, 0.45),
        (.blemmiSeatedRest, 0.65),
        (.blemmiReachScroll, 0.45)
    ]

    /// Total duration of one full seated idle cycle before wrapping.
    public static let seatedIdleTotalDuration: Double = seatedIdleSequence.reduce(0.0) { $0 + $1.duration }

    /// Samples the continuous seated idle sequence with deterministic per-actor randomness
    /// (phase offset + speed multiplier) so multiple seated Blemmis are never synchronized.
    public static func seatedIdleFrame(atTime t: Double, actorSeed: Int) -> CharacterID {
        let total = seatedIdleTotalDuration
        // Deterministic hash for phase & speed variation
        let h = abs(actorSeed &* 2654435761)
        let speedMultiplier = actorSeed == 0 ? 1.0 : (0.78 + Double(h % 47) / 100.0) // 0.78x ... 1.24x
        let phaseOffset = actorSeed == 0 ? 0.0 : (Double((h / 53) % 1000) / 1000.0) * total

        let scaled = (t * speedMultiplier + phaseOffset).truncatingRemainder(dividingBy: total)
        let wrapped = scaled >= 0 ? scaled : scaled + total

        var cursor = 0.0
        for step in seatedIdleSequence {
            cursor += step.duration
            if wrapped < cursor {
                return step.sprite
            }
        }
        return .blemmiWorking
    }

    /// Representative poses shown in the Cast & Help gallery.
    public static var galleryCast: [CharacterID] {
        [
            .blemmiSeatedRest,
            .blemmiWorking,
            .blemmiWorkingFlip,
            .blemmiClubSwing,
            .blemmiCupSip,
            .blemmiWatching,
            .blemmiTorch,
            .blemmiBrace,
            .blemmiBaby,
            .blemmiBudLump,
            .blemmiBud1,
            .blemmiBud2,
            .blemmiGulp1,
            .blemmiGulp2,
            .blemmiThrow,
            .blemmiCartwheel1,
            .blemmiCartwheel2,
            .angelCarry1
        ]
    }

    /// Terse goofy Blemmi-talk (never mean or shaming).
    public var quips: [String] {
        switch self {
        case .blemmiSeatedRest:
            return ["hmm.", "...", "mm."]
        case .blemmiReachScroll, .blemmiWorking, .blemmiWorkingFlip:
            return ["hmm.", "skritch.", "flip.", "mm."]
        case .blemmiReachClub, .blemmiTwirling, .blemmiClubSwing:
            return ["fwoosh.", "whirl.", "swish.", "bonk?"]
        case .blemmiReachCup, .blemmiCup, .blemmiCupSip:
            return ["sipp.", "mm.", "warm.", "ah."]
        case .blemmiDone:
            return ["mhm.", "aye.", "good.", "nyeh."]
        case .blemmiWatching:
            return ["hrrm. oi.", "mm-mm.", "bonk?", "bluh.", "hey."]
        case .blemmiPointing:
            return ["thataway.", "yonder.", "over yon.", "hup.", "nope."]
        case .blemmiTorch:
            return ["pffft.", "snuff.", "dark now.", "hush."]
        case .blemmiCharging:
            return ["blm blm.", "hup hup.", "bonk bonk.", "more."]
        case .blemmiBaby:
            return ["buh.", "meep.", "blp.", "wee!"]
        case .blemmiBudLump, .blemmiBud1, .blemmiBud2:
            return ["lump.", "bloop.", "pop.", "two now."]
        case .blemmiGulp1, .blemmiGulp2:
            return ["glorp.", "chomp.", "mmph.", "big now."]
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return ["whee.", "fwoop.", "tumble.", "bye."]
        case .blemmiThrow:
            return ["yeet.", "hup!", "catch.", "toss."]
        case .blemmiBrace:
            return ["hup.", "stack.", "steady.", "oof."]
        case .angelCarry1, .angelCarry2:
            return ["up.", "come along.", "down yon.", "aloft."]
        }
    }
}

/// Additional terse goofy lines for escalation and choreography events.
public enum AdmonitionLines {
    public static let returnToTask: [String] = [
        "mhm. aye.",
        "good.",
        "nyeh. ok.",
        "hmm. better.",
        "blmp."
    ]

    public static let pokeMultiply: [String] = [
        "bloop. two now.",
        "boop -> bud.",
        "blm blm.",
        "pop. another.",
        "again."
    ]

    public static let siegeLines: [String] = [
        "bonk bonk.",
        "many blemmis.",
        "crowded.",
        "dark now.",
        "hrmmm."
    ]

    public static let vowLockedLines: [String] = [
        "mm-mm. timer.",
        "vow time.",
        "nope. wait.",
        "hrrm. not yet."
    ]

    public static func pick(from list: [String], seed: Int) -> String {
        guard !list.isEmpty else { return "hrrm." }
        return list[abs(seed) % list.count]
    }
}
