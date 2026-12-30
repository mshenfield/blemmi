import Foundation

/// Category of illustrated figure in Blemmi's High Gothic cast.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case angel
}

/// Every illustrated animation frame in Blemmi's cast (Blemmye + carrier Angel).
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    // Chill on-task poses & real frame-by-frame idle motion pairs
    case blemmiWorking = "blemmi_working"
    case blemmiWorkingFlip = "blemmi_working_flip"
    case blemmiTwirling = "blemmi_twirling"
    case blemmiClubSwing = "blemmi_club_swing"
    case blemmiCup = "blemmi_cup"
    case blemmiCupSip = "blemmi_cup_sip"
    case blemmiDone = "blemmi_done"

    // Blocking & choreographed scenario frames
    case blemmiWatching = "blemmi_watching"
    case blemmiPointing = "blemmi_pointing"
    case blemmiTorch = "blemmi_torch"
    case blemmiCharging = "blemmi_charging"
    case blemmiBaby = "blemmi_baby"
    case blemmiBud1 = "blemmi_bud_1"
    case blemmiBud2 = "blemmi_bud_2"
    case blemmiGulp1 = "blemmi_gulp_1"
    case blemmiGulp2 = "blemmi_gulp_2"
    case blemmiCartwheel1 = "blemmi_cartwheel_1"
    case blemmiCartwheel2 = "blemmi_cartwheel_2"
    case blemmiThrow = "blemmi_throw"
    case blemmiBrace = "blemmi_brace"

    // High Gothic carrier Angel (swoops from top of screen to move / carry Blemmies)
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
        case .blemmiWorking: return "Blemmi (Writing)"
        case .blemmiWorkingFlip: return "Blemmi (Page Flip)"
        case .blemmiTwirling: return "Blemmi (Club Twirl)"
        case .blemmiClubSwing: return "Blemmi (Club Swing)"
        case .blemmiCup: return "Blemmi (Warm Cup)"
        case .blemmiCupSip: return "Blemmi (Sipping)"
        case .blemmiDone: return "Blemmi (Done)"
        case .blemmiWatching: return "Blemmi (Watching)"
        case .blemmiPointing: return "Blemmi (Pointing)"
        case .blemmiTorch: return "Blemmi (Lights Out)"
        case .blemmiCharging: return "Blemmi (Charging)"
        case .blemmiBaby: return "Baby Blemmi"
        case .blemmiBud1: return "Blemmi (Budding)"
        case .blemmiBud2: return "Blemmi (Pop!)"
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
        case .blemmiWorking, .blemmiWorkingFlip:
            return "Writes and flips parchment pages while you work."
        case .blemmiTwirling, .blemmiClubSwing:
            return "Casually swings its club in the corner."
        case .blemmiCup, .blemmiCupSip:
            return "Sips a warm clay cup on task."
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
        case .blemmiBud1, .blemmiBud2:
            return "Buds off new baby Blemmies right out of its torso."
        case .blemmiGulp1, .blemmiGulp2:
            return "Swallows baby Blemmies and swells huge."
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return "Cartwheels off screen when you get back to work."
        case .blemmiThrow:
            return "Tosses a baby Blemmi across the window."
        case .blemmiBrace:
            return "Holds up the Blemmi pyramid."
        case .angelCarry1, .angelCarry2:
            return "Swoops from the top of the screen to relocate or carry Blemmies away."
        }
    }

    /// Chill on-task animation sequences (each played with real claymation frame swaps).
    public static var chillIdleLoops: [[CharacterID]] {
        [
            [.blemmiWorking, .blemmiWorking, .blemmiWorking, .blemmiWorkingFlip],
            [.blemmiTwirling, .blemmiTwirling, .blemmiClubSwing, .blemmiClubSwing],
            [.blemmiCup, .blemmiCup, .blemmiCupSip, .blemmiCupSip]
        ]
    }

    /// Representative poses shown in the Cast & Help gallery.
    public static var galleryCast: [CharacterID] {
        [
            .blemmiWorking,
            .blemmiWorkingFlip,
            .blemmiClubSwing,
            .blemmiCupSip,
            .blemmiWatching,
            .blemmiTorch,
            .blemmiBrace,
            .blemmiBaby,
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
        case .blemmiWorking, .blemmiWorkingFlip:
            return ["hmm.", "skritch.", "flip.", "mm."]
        case .blemmiTwirling, .blemmiClubSwing:
            return ["fwoosh.", "whirl.", "swish.", "bonk?"]
        case .blemmiCup, .blemmiCupSip:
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
        case .blemmiBud1, .blemmiBud2:
            return ["bloop.", "pop.", "two now.", "bud."]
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
