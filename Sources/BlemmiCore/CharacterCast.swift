import Foundation

/// Category of illustrated figure/prop in Blemmi's High Gothic cast.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case angel
    case candle
    case ornament
}

/// The 3 slow, laconic seated core activities that Blemmi loops calmly and rotates roughly every 10 minutes.
public enum SeatedActivity: String, Codable, CaseIterable, Identifiable, Sendable {
    case reading
    case clubSwing
    case cupSip

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .reading: return "Reading"
        case .clubSwing: return "Club swing"
        case .cupSip: return "Warm cup"
        }
    }

    /// Intermediate prop reach/put-down sprite bridging this activity and `.blemmiSeatedRest`.
    public var reachSprite: CharacterID {
        switch self {
        case .reading: return .blemmiReachScroll
        case .clubSwing: return .blemmiReachClub
        case .cupSip: return .blemmiReachCup
        }
    }

    /// Slow, laconic recurring animation loop for this activity (sprite + hold duration in seconds).
    public var loopSteps: [(sprite: CharacterID, duration: Double)] {
        switch self {
        case .reading:
            return [
                (.blemmiRead1, 2.3),
                (.blemmiRead2, 2.0),
                (.blemmiRead3, 0.45),
                (.blemmiRead4, 0.45),
                (.blemmiRead5, 0.55) // Smooth page settle onto left side before resuming!
            ]
        case .clubSwing:
            return [
                (.blemmiClub1, 1.4),
                (.blemmiClub2, 0.95),
                (.blemmiClub3, 1.4),
                (.blemmiClub2, 0.95)
            ]
        case .cupSip:
            return [
                (.blemmiCup1, 2.5),
                (.blemmiCup2, 0.85),
                (.blemmiCup3, 1.9),
                (.blemmiCup2, 0.85)
            ]
        }
    }

    public var loopDuration: Double {
        loopSteps.reduce(0.0) { $0 + $1.duration }
    }

    /// Samples this activity's slow recurring loop at elapsed time `t`.
    public func sampleSprite(atTime t: Double) -> CharacterID {
        let total = loopDuration
        let wrapped = t.truncatingRemainder(dividingBy: total)
        let pos = wrapped >= 0 ? wrapped : wrapped + total
        var cursor = 0.0
        for step in loopSteps {
            cursor += step.duration
            if pos < cursor {
                return step.sprite
            }
        }
        return loopSteps[0].sprite
    }
}

/// Every illustrated animation frame in Blemmi's cast (17 pixel-locked seated frames,
/// 8 proportion-locked standing frames, 2 carrier Angel frames, 3 flickering medieval candles).
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    // 17 pixel-locked seated frames (all cropped to one shared union bbox for constant Blemmi size)
    case blemmiSeatedRest = "blemmi_seated_rest"
    case blemmiReachScroll = "blemmi_reach_scroll"
    case blemmiReachClub = "blemmi_reach_club"
    case blemmiReachCup = "blemmi_reach_cup"

    case blemmiRead1 = "blemmi_read_1"
    case blemmiRead2 = "blemmi_read_2"
    case blemmiRead3 = "blemmi_read_3"
    case blemmiRead4 = "blemmi_read_4"
    case blemmiRead5 = "blemmi_read_5"

    case blemmiClub1 = "blemmi_club_1"
    case blemmiClub2 = "blemmi_club_2"
    case blemmiClub3 = "blemmi_club_3"

    case blemmiCup1 = "blemmi_cup_1"
    case blemmiCup2 = "blemmi_cup_2"
    case blemmiCup3 = "blemmi_cup_3"

    case blemmiConjure1 = "blemmi_conjure_1"
    case blemmiConjure2 = "blemmi_conjure_2"
    case blemmiConcernedUp = "blemmi_concerned_up"
    case blemmiShakeClub1 = "blemmi_shake_club_1"
    case blemmiShakeClub2 = "blemmi_shake_club_2"
    case blemmiSnuffCandle1 = "blemmi_snuff_candle_1"
    case blemmiSnuffCandle2 = "blemmi_snuff_candle_2"

    // 9 normalized standing / peeking Blemmi poses
    case blemmiDone = "blemmi_done"
    case blemmiWatching = "blemmi_watching"
    case blemmiPointing = "blemmi_pointing"
    case blemmiTorch = "blemmi_torch"
    case blemmiCharging = "blemmi_charging"
    case blemmiBrace = "blemmi_brace"
    case blemmiPeekCursor = "blemmi_peek_cursor"
    case blemmiCartwheel1 = "blemmi_cartwheel_1"
    case blemmiCartwheel2 = "blemmi_cartwheel_2"

    // 2 High Gothic carrier Angel frames
    case angelCarry1 = "angel_carry_1"
    case angelCarry2 = "angel_carry_2"

    // 3 pixel-locked flickering medieval beeswax candle frames
    case candle1 = "candle_1"
    case candle2 = "candle_2"
    case candle3 = "candle_3"

    // 2 illuminated manuscript marginalia border vine textures
    case vineCornerGothic = "vine_corner_gothic"
    case vineEdgeGothic = "vine_edge_gothic"

    public var id: String { rawValue }

    /// Bundled PNG filename without extension.
    public var spriteName: String { rawValue }

    public var kind: CharacterKind {
        switch self {
        case .angelCarry1, .angelCarry2:
            return .angel
        case .candle1, .candle2, .candle3:
            return .candle
        case .vineCornerGothic, .vineEdgeGothic:
            return .ornament
        default:
            return .blemmye
        }
    }

    public var displayName: String {
        switch self {
        case .blemmiSeatedRest: return "Blemmi (Resting)"
        case .blemmiReachScroll: return "Blemmi (Reach Book)"
        case .blemmiReachClub: return "Blemmi (Reach Club)"
        case .blemmiReachCup: return "Blemmi (Reach Cup)"
        case .blemmiRead1, .blemmiRead2: return "Blemmi (Reading)"
        case .blemmiRead3, .blemmiRead4, .blemmiRead5: return "Blemmi (Page Turn)"
        case .blemmiClub1, .blemmiClub2, .blemmiClub3: return "Blemmi (Club Swing)"
        case .blemmiCup1, .blemmiCup2, .blemmiCup3: return "Blemmi (Warm Cup)"
        case .blemmiConjure1, .blemmiConjure2: return "Blemmi (Lighting Candle)"
        case .blemmiConcernedUp: return "Blemmi (Concerned)"
        case .blemmiShakeClub1, .blemmiShakeClub2: return "Blemmi (Club Shake)"
        case .blemmiSnuffCandle1, .blemmiSnuffCandle2: return "Blemmi (Candle Snuff)"
        case .blemmiDone: return "Blemmi (Done)"
        case .blemmiWatching: return "Blemmi (Watching)"
        case .blemmiPointing: return "Blemmi (Pointing)"
        case .blemmiTorch: return "Blemmi (Lights Out)"
        case .blemmiCharging: return "Blemmi (Leaping)"
        case .blemmiBrace: return "Blemmi (Stack Base)"
        case .blemmiPeekCursor: return "Blemmi (Cursor Creep)"
        case .blemmiCartwheel1, .blemmiCartwheel2: return "Blemmi (Cartwheel)"
        case .angelCarry1, .angelCarry2: return "Carrier Angel"
        case .candle1, .candle2, .candle3: return "Beeswax Candle"
        case .vineCornerGothic, .vineEdgeGothic: return "Marginalia Vine"
        }
    }

    /// Concise description for the Cast & Help gallery.
    public var note: String {
        switch self {
        case .blemmiSeatedRest:
            return "Canonical calm hub pose with book, club, and cup resting nearby."
        case .blemmiReachScroll, .blemmiRead1, .blemmiRead2, .blemmiRead3, .blemmiRead4, .blemmiRead5:
            return "Reads calmly at 12 fps, flips pages, and watches each page settle."
        case .blemmiReachClub, .blemmiClub1, .blemmiClub2, .blemmiClub3:
            return "Lazily swings its wooden club back and forth at 16 fps."
        case .blemmiReachCup, .blemmiCup1, .blemmiCup2, .blemmiCup3:
            return "Unhurriedly lifts and sips a warm clay cup at 12 fps."
        case .blemmiConjure1, .blemmiConjure2:
            return "Sends glowing candle flames out to expand into beeswax candles."
        case .blemmiConcernedUp:
            return "Click reaction: looks straight up with wide concerned brows."
        case .blemmiShakeClub1, .blemmiShakeClub2:
            return "Click reaction: hoists and briskly shakes its knobby club."
        case .blemmiSnuffCandle1, .blemmiSnuffCandle2:
            return "Click reaction: blows & lowers a brass snuffer bell with smoke curl."
        case .blemmiDone:
            return "Laurel sprig when you return to your task."
        case .blemmiWatching:
            return "Stands tall with club and riveted shield."
        case .blemmiPointing:
            return "Points back toward your task."
        case .blemmiTorch:
            return "Candle-snuffer and taper. Dims the lights."
        case .blemmiCharging:
            return "Bounds briskly into stack formation."
        case .blemmiBrace:
            return "Stacks shoulder-to-shoulder into growing walls."
        case .blemmiPeekCursor:
            return "Creeps slyly beside your mouse cursor peeking around its shield."
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return "Smoothly cartwheels off screen when you get back to work."
        case .angelCarry1, .angelCarry2:
            return "Swoops from the top of the screen to carry Blemmis away."
        case .candle1, .candle2, .candle3:
            return "Flickering beeswax taper in hammered brass chamberstick."
        case .vineCornerGothic, .vineEdgeGothic:
            return "Gold-leaf acanthus marginalia vines that creep inward to frame the window."
        }
    }

    /// Samples a slow, desynchronized seated activity for seated Blemmis (~10 min random switches).
    public static func desynchronizedSeatedFrame(atTime t: Double, actorSeed: Int) -> CharacterID {
        let h = abs(actorSeed &* 2654435761)
        let activities = SeatedActivity.allCases
        let startIndex = h % activities.count
        let speed = 0.84 + Double((h / 7) % 35) / 100.0
        let phaseOffset = Double((h / 53) % 600) / 100.0
        let switchPeriod = 480.0 + Double((h / 131) % 241)

        let scaledT = max(0.0, t * speed)
        let block = Int(scaledT / switchPeriod)
        let withinBlock = scaledT.truncatingRemainder(dividingBy: switchPeriod)
        let current = activities[(startIndex + block) % activities.count]
        let next = activities[(startIndex + block + 1) % activities.count]

        let transitionDur = 1.8
        if withinBlock >= switchPeriod - transitionDur {
            let tr = withinBlock - (switchPeriod - transitionDur)
            if tr < 0.55 {
                return current.reachSprite
            } else if tr < 1.25 {
                return .blemmiSeatedRest
            } else {
                return next.reachSprite
            }
        }
        return current.sampleSprite(atTime: withinBlock + phaseOffset)
    }

    /// Representative poses shown in the Cast & Help gallery.
    public static var galleryCast: [CharacterID] {
        [
            .blemmiSeatedRest,
            .blemmiRead4,
            .blemmiClub1,
            .blemmiCup3,
            .blemmiConcernedUp,
            .blemmiShakeClub1,
            .blemmiSnuffCandle2,
            .blemmiPeekCursor,
            .candle1,
            .vineCornerGothic,
            .blemmiBrace,
            .blemmiCartwheel1,
            .angelCarry1
        ]
    }

    /// Terse goofy Blemmi-talk (never mean or shaming).
    public var quips: [String] {
        switch self {
        case .blemmiSeatedRest:
            return ["hmm.", "...", "mm."]
        case .blemmiReachScroll, .blemmiRead1, .blemmiRead2, .blemmiRead3, .blemmiRead4, .blemmiRead5:
            return ["hmm.", "skritch.", "flip.", "mm."]
        case .blemmiReachClub, .blemmiClub1, .blemmiClub2, .blemmiClub3:
            return ["fwoosh.", "whirl.", "swish.", "bonk?"]
        case .blemmiReachCup, .blemmiCup1, .blemmiCup2, .blemmiCup3:
            return ["sipp.", "mm.", "warm.", "ah."]
        case .blemmiConjure1, .blemmiConjure2:
            return ["poof.", "light.", "cozy.", "more wax."]
        case .blemmiConcernedUp:
            return ["hmm?", "oi?", "uh...", "wuh?"]
        case .blemmiShakeClub1, .blemmiShakeClub2:
            return ["bonk?", "hrm!", "eh!", "shoo."]
        case .blemmiSnuffCandle1, .blemmiSnuffCandle2:
            return ["pffft.", "snuff.", "hush.", "poof."]
        case .blemmiDone:
            return ["mhm.", "aye.", "good.", "nyeh."]
        case .blemmiWatching:
            return ["hrrm. oi.", "mm-mm.", "bonk?", "bluh.", "hey."]
        case .blemmiPointing:
            return ["thataway.", "yonder.", "over yon.", "hup.", "nope."]
        case .blemmiTorch:
            return ["pffft.", "snuff.", "dark now.", "hush."]
        case .blemmiCharging:
            return ["blm blm.", "hup hup.", "bonk bonk.", "hup."]
        case .blemmiBrace:
            return ["hup.", "stack.", "steady.", "oof."]
        case .blemmiPeekCursor:
            return ["hmm.", "whatcha clickin?", "oi.", "peek."]
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return ["whee.", "fwoop.", "tumble.", "bye."]
        case .angelCarry1, .angelCarry2:
            return ["up.", "come along.", "down yon.", "aloft."]
        case .candle1, .candle2, .candle3:
            return ["flicker.", "warm."]
        case .vineCornerGothic, .vineEdgeGothic:
            return ["creep.", "gold leaf."]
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
        "blm blm.",
        "hup. another.",
        "march.",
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
