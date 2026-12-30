import Foundation

/// Category of medieval companion/admonisher figure.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case monster
}

/// Every illustrated figure in Blemmi's High Gothic medieval cast.
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    // Primary character: The Blemmye across 6 continuous app scenarios
    case blemmiWorking = "blemmi_working"
    case blemmiWatching = "blemmi_watching"
    case blemmiPointing = "blemmi_pointing"
    case blemmiTorch = "blemmi_torch"
    case blemmiCharging = "blemmi_charging"
    case blemmiDone = "blemmi_done"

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
        case .blemmiWorking, .blemmiWatching, .blemmiPointing, .blemmiTorch, .blemmiCharging, .blemmiDone:
            return .blemmye
        case .gargoyle, .sciapod, .cynocephalus, .wyvern, .cockatrice:
            return .monster
        }
    }

    public var displayName: String {
        switch self {
        case .blemmiWorking: return "Blemmi (Working)"
        case .blemmiWatching: return "Blemmi (Watching)"
        case .blemmiPointing: return "Blemmi (Admonishing)"
        case .blemmiTorch: return "Blemmi (Lights Out)"
        case .blemmiCharging: return "Blemmi (Multiplying)"
        case .blemmiDone: return "Blemmi (Complete)"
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
        case .blemmiWatching: return "Club and vermilion buckler. Side-eye."
        case .blemmiPointing: return "Points back toward your task."
        case .blemmiTorch: return "Brass candle-snuffer. Dims the lights."
        case .blemmiCharging: return "Club raised. Multiplies across your screen."
        case .blemmiDone: return "Laurel sprig and closed scroll. Approves."
        case .gargoyle: return "Carved limestone. Blank stone eyes."
        case .sciapod: return "Monopod shading itself with one giant foot."
        case .cynocephalus: return "Hound-headed pilgrim with walking staff."
        case .wyvern: return "Knotted-tail psalter dragon."
        case .cockatrice: return "Rooster-headed winged serpent."
        }
    }

    /// All 6 continuous Blemmye scenario poses.
    public static var blemmyePoses: [CharacterID] {
        [.blemmiWorking, .blemmiWatching, .blemmiPointing, .blemmiTorch, .blemmiCharging, .blemmiDone]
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

    /// Terse character-specific quips.
    public var quips: [String] {
        switch self {
        case .blemmiWorking:
            return ["...", "carry on.", "quietly now.", "hmm."]
        case .blemmiWatching:
            return ["wrong window.", "no.", "not on the list.", "is this your task?", "i saw that."]
        case .blemmiPointing:
            return ["over there.", "back to work.", "not this tab.", "put it down."]
        case .blemmiTorch:
            return ["lights out.", "too bright in here.", "candle's out.", "focus."]
        case .blemmiCharging:
            return ["now there's more.", "still here?", "we brought ourselves.", "close it.", "this is an abomination."]
        case .blemmiDone:
            return ["better.", "good.", "done.", "acceptable."]
        case .gargoyle:
            return ["stone cold no.", "leave.", "perched here till you leave.", "watching."]
        case .sciapod:
            return ["still here?", "even i stayed put.", "bad shade.", "wrong tab."]
        case .cynocephalus:
            return ["unworthy.", "not on the ledger.", "really?", "back."]
        case .wyvern:
            return ["close it.", "bold choice.", "no.", "back to the scroll."]
        case .cockatrice:
            return ["staring.", "don't test me.", "wrong window.", "no."]
        }
    }
}

/// Additional terse lines for specific escalation events.
public enum AdmonitionLines {
    public static let returnToTask: [String] = [
        "better.",
        "good.",
        "carry on.",
        "finally.",
        "acceptable."
    ]

    public static let pokeMultiply: [String] = [
        "don't poke me.",
        "that makes two.",
        "rude. here's another.",
        "nice try.",
        "still multiplying."
    ]

    public static let siegeLines: [String] = [
        "lights out.",
        "this is an abomination.",
        "the whole bestiary is here.",
        "we live here now.",
        "you asked for this."
    ]

    public static let vowLockedLines: [String] = [
        "timer isn't done.",
        "you took a vow.",
        "no safe word.",
        "wait it out."
    ]

    public static func pick(from list: [String], seed: Int) -> String {
        guard !list.isEmpty else { return "no." }
        return list[abs(seed) % list.count]
    }
}
