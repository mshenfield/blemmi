import Foundation

/// Category of medieval companion/admonisher figure.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case churchWeirdo
    case nun
}

/// Every illustrated figure in Blemmi's medieval cast.
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    case blemmiCalm = "blemmi_calm"
    case blemmiAnnoyed = "blemmi_annoyed"
    case blemmiAngry = "blemmi_angry"
    case gargoyle = "gargoyle"
    case churchGrotesque = "church_grotesque"
    case nunCornette = "nun_cornette"
    case nunBenedictine = "nun_benedictine"
    case nunBridgettine = "nun_bridgettine"
    case nunCarmelite = "nun_carmelite"
    case nunDominican = "nun_dominican"

    public var id: String { rawValue }

    /// Bundled PNG filename without extension.
    public var spriteName: String { rawValue }

    public var kind: CharacterKind {
        switch self {
        case .blemmiCalm, .blemmiAnnoyed, .blemmiAngry:
            return .blemmye
        case .gargoyle, .churchGrotesque:
            return .churchWeirdo
        case .nunCornette, .nunBenedictine, .nunBridgettine, .nunCarmelite, .nunDominican:
            return .nun
        }
    }

    public var displayName: String {
        switch self {
        case .blemmiCalm: return "Blemmi"
        case .blemmiAnnoyed: return "Blemmi (Watching)"
        case .blemmiAngry: return "Blemmi (Staring)"
        case .gargoyle: return "Cathedral Gargoyle"
        case .churchGrotesque: return "Church Grotesque"
        case .nunCornette: return "Daughter of Charity"
        case .nunBenedictine: return "Benedictine Sister"
        case .nunBridgettine: return "Bridgettine Sister"
        case .nunCarmelite: return "Carmelite Sister"
        case .nunDominican: return "Dominican Sister"
        }
    }

    /// Concise historical note (habit/headpiece or architectural origin).
    public var note: String {
        switch self {
        case .blemmiCalm: return "Headless companion. Quietly present."
        case .blemmiAnnoyed: return "Club and red buckler. Inscrutable."
        case .blemmiAngry: return "Unblinking. Multiplies when ignored."
        case .gargoyle: return "Gothic limestone. Judges from above."
        case .churchGrotesque: return "Carved stone chimera. Side-eye."
        case .nunCornette: return "Starched winged cornette, blue-grey habit."
        case .nunBenedictine: return "Starched white wimple, black veil and tunic."
        case .nunBridgettine: return "Linen crown with five red dots, grey habit."
        case .nunCarmelite: return "Brown scapular, white guimpe and mantle."
        case .nunDominican: return "White tunic and scapular, black cappa."
        }
    }

    /// Distinct figures shown in the Cast gallery (excluding mood duplicates of Blemmi).
    public static var galleryCast: [CharacterID] {
        [
            .blemmiCalm,
            .gargoyle,
            .churchGrotesque,
            .nunCornette,
            .nunBenedictine,
            .nunBridgettine,
            .nunCarmelite,
            .nunDominican
        ]
    }

    /// Pool of admonishers summoned when the user wanders off-task.
    public static var admonisherPool: [CharacterID] {
        [
            .nunCornette,
            .nunBenedictine,
            .nunBridgettine,
            .nunCarmelite,
            .nunDominican,
            .gargoyle,
            .churchGrotesque,
            .blemmiAngry,
            .blemmiAnnoyed
        ]
    }

    /// Pool of order-specific nuns for admonition.
    public static var nunPool: [CharacterID] {
        [.nunCornette, .nunBenedictine, .nunBridgettine, .nunCarmelite, .nunDominican]
    }

    /// Terse character-specific quips.
    public var quips: [String] {
        switch self {
        case .blemmiCalm:
            return ["...", "hmm.", "carry on.", "better.", "quietly now."]
        case .blemmiAnnoyed:
            return ["wrong window.", "no.", "not on the list.", "is this your task?", "i saw that.", "curious choice."]
        case .blemmiAngry:
            return ["still here.", "we brought more of us.", "close it.", "this is an abomination.", "back to work."]
        case .gargoyle:
            return ["stone cold no.", "i've watched worse. barely.", "leave this place.", "perched here till you leave."]
        case .churchGrotesque:
            return ["odd choice.", "hm.", "not this.", "watching."]
        case .nunCornette:
            return ["ruler's out.", "put it down.", "bold choice.", "this tab ends now."]
        case .nunBenedictine:
            return ["unimpressed.", "silence. back to work.", "this isn't the task.", "truly?"]
        case .nunBridgettine:
            return ["*rings bell* no.", "five dots. zero excuses.", "wrong scroll.", "back."]
        case .nunCarmelite:
            return ["not on the parchment.", "over there.", "we checked the list.", "try again."]
        case .nunDominican:
            return ["objection.", "really? right now?", "close it.", "still looking."]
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
        "hmm. okay."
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
        "the whole abbey is watching.",
        "this is an abomination.",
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
