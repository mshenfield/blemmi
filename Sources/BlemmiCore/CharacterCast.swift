import Foundation

/// Category of medieval companion/admonisher figure.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case monster
}

/// Every illustrated figure in Blemmi's High Gothic medieval cast.
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    // Primary character: The Blemmye — chill on-task poses + blocking poses
    case blemmiWorking = "blemmi_working"
    case blemmiTwirling = "blemmi_twirling"
    case blemmiCup = "blemmi_cup"
    case blemmiDone = "blemmi_done"
    case blemmiWatching = "blemmi_watching"
    case blemmiPointing = "blemmi_pointing"
    case blemmiTorch = "blemmi_torch"
    case blemmiCharging = "blemmi_charging"

    // Cathedral gargoyle & medieval bestiary monsters
    case gargoyle = "gargoyle"
    case sciapod = "sciapod"
    case cynocephalus = "cynocephalus"
    case wyvern = "wyvern"
    case cockatrice = "cockatrice"

    public var id: String { rawValue }

    /// Bundled PNG filename without extension.
    public var spriteName: String { rawValue }

    public var kind: CharacterKind {
        switch self {
        case .blemmiWorking, .blemmiTwirling, .blemmiCup, .blemmiDone,
             .blemmiWatching, .blemmiPointing, .blemmiTorch, .blemmiCharging:
            return .blemmye
        case .gargoyle, .sciapod, .cynocephalus, .wyvern, .cockatrice:
            return .monster
        }
    }

    public var displayName: String {
        switch self {
        case .blemmiWorking: return "Blemmi (Writing)"
        case .blemmiTwirling: return "Blemmi (Spinning Club)"
        case .blemmiCup: return "Blemmi (Sipping Cup)"
        case .blemmiDone: return "Blemmi (Done)"
        case .blemmiWatching: return "Blemmi (Watching)"
        case .blemmiPointing: return "Blemmi (Pointing)"
        case .blemmiTorch: return "Blemmi (Lights Out)"
        case .blemmiCharging: return "Blemmi (Multiplying)"
        case .gargoyle: return "Cathedral Gargoyle"
        case .sciapod: return "Sciapod"
        case .cynocephalus: return "Cynocephalus"
        case .wyvern: return "Bestiary Wyvern"
        case .cockatrice: return "Cockatrice"
        }
    }

    /// Concise note on role or medieval bestiary origin.
    public var note: String {
        switch self {
        case .blemmiWorking: return "Quill and scroll. Works quietly beside you."
        case .blemmiTwirling: return "Casually spins its club while you focus."
        case .blemmiCup: return "Sips a warm clay cup in the corner."
        case .blemmiDone: return "Laurel sprig and rolled scroll."
        case .blemmiWatching: return "Club and riveted red shield. Watching."
        case .blemmiPointing: return "Points back toward your task."
        case .blemmiTorch: return "Brass candle-snuffer. Dims the lights."
        case .blemmiCharging: return "Club raised. Multiplies across your screen."
        case .gargoyle: return "Carved limestone. Blank stone eyes."
        case .sciapod: return "Monopod shading itself with one giant foot."
        case .cynocephalus: return "Hound-headed medieval pilgrim with staff."
        case .wyvern: return "Knotted-tail psalter dragon."
        case .cockatrice: return "Rooster-headed winged serpent."
        }
    }

    /// Chill on-task poses that Blemmi gently cycles through while you focus.
    public static var chillIdlePoses: [CharacterID] {
        [.blemmiWorking, .blemmiTwirling, .blemmiCup]
    }

    /// All 8 continuous Blemmye poses.
    public static var blemmyePoses: [CharacterID] {
        [
            .blemmiWorking,
            .blemmiTwirling,
            .blemmiCup,
            .blemmiDone,
            .blemmiWatching,
            .blemmiPointing,
            .blemmiTorch,
            .blemmiCharging
        ]
    }

    /// Gargoyle and medieval bestiary monsters.
    public static var monsterPool: [CharacterID] {
        [.gargoyle, .sciapod, .cynocephalus, .wyvern, .cockatrice]
    }

    /// Full cast shown in the Cast & Help gallery.
    public static var galleryCast: [CharacterID] {
        blemmyePoses + monsterPool
    }

    /// Weighted admonisher pool: primarily Blemmyes, reinforced by the gargoyle & bestiary monsters.
    public static var admonisherPool: [CharacterID] {
        [
            .blemmiCharging,
            .blemmiPointing,
            .blemmiWatching,
            .gargoyle,
            .blemmiCharging,
            .sciapod,
            .blemmiTorch,
            .cynocephalus,
            .blemmiPointing,
            .wyvern,
            .cockatrice
        ]
    }

    /// Terse goofy monster-talk and medieval creature sounds (never mean or shaming).
    public var quips: [String] {
        switch self {
        case .blemmiWorking:
            return ["hmm.", "skritch.", "...", "mm."]
        case .blemmiTwirling:
            return ["fwoosh.", "whirl.", "hmm.", "twirl."]
        case .blemmiCup:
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
            return ["blm blm.", "more of us.", "hup hup.", "bonk bonk.", "blop."]
        case .gargoyle:
            return ["grrrm.", "krrk.", "*clack*", "hmph."]
        case .sciapod:
            return ["flomp.", "fwoomp.", "mm.", "foot up."]
        case .cynocephalus:
            return ["woof.", "arff.", "*sniffs*", "hrmf."]
        case .wyvern:
            return ["hssss.", "krr.", "grrk.", "*smoke*"]
        case .cockatrice:
            return ["krraawk.", "bawk.", "cluck.", "*stares*"]
        }
    }
}

/// Additional terse monster-talk lines for specific escalation events.
public enum AdmonitionLines {
    public static let returnToTask: [String] = [
        "mhm. aye.",
        "good.",
        "nyeh. ok.",
        "hmm. better.",
        "blmp."
    ]

    public static let pokeMultiply: [String] = [
        "blop. two now.",
        "boop -> more.",
        "blm blm.",
        "hup. another.",
        "again."
    ]

    public static let siegeLines: [String] = [
        "bonk bonk.",
        "many beasts.",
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
