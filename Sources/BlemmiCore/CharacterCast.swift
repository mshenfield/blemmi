import Foundation

/// Category of illustrated figure/prop in Blemmi's High Gothic cast.
public enum CharacterKind: String, Codable, CaseIterable, Sendable {
    case blemmye
    case angel
    case candle
}

/// The 3 slow, laconic seated core activities that Blemmi loops calmly and rotates roughly every 7 minutes.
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

    /// Drawn frame-by-frame cel loop for this activity (sprite + hold duration in seconds).
    public var loopSteps: [(sprite: CharacterID, duration: Double)] {
        switch self {
        case .reading:
            return [
                (.blemmiRead1, 2.2),
                (.blemmiRead2, 0.12),
                (.blemmiRead2b, 0.10),
                (.blemmiRead3, 0.10),
                (.blemmiRead3b, 0.10),
                (.blemmiRead4, 0.10),
                (.blemmiRead4b, 0.10),
                (.blemmiRead5, 0.18)
            ]
        case .clubSwing:
            return [
                (.blemmiClub1, 0.45),
                (.blemmiClubWideR, 0.22),
                (.blemmiClub1, 0.12),
                (.blemmiClubWideMid, 0.10),
                (.blemmiClubWideL1, 0.12),
                (.blemmiClubWideL2, 0.24),
                (.blemmiClubWideL1, 0.12),
                (.blemmiClubWideMid, 0.10)
            ]
        case .cupSip:
            return [
                (.blemmiCup1, 1.9),
                (.blemmiCup1b, 0.16),
                (.blemmiCup2, 0.16),
                (.blemmiCup2b, 0.16),
                (.blemmiCup3, 0.65),
                (.blemmiCup2b, 0.16),
                (.blemmiCup2, 0.16),
                (.blemmiCup1b, 0.16)
            ]
        }
    }

    public var loopDuration: Double {
        loopSteps.reduce(0.0) { $0 + $1.duration }
    }

    /// Samples this activity's recurring loop at elapsed time `t`.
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

/// Every hand-drawn illustrated cel frame in Blemmi's cast (62 PNGs total:
/// 39 pixel-locked seated/club/reaction cels, 6 stout stand-up cels, 4 standing-transition cels,
/// 8 proportion-matched stout standing/exit poses, 2 carrier Angel frames, and 3 beeswax candle frames).
public enum CharacterID: String, Codable, CaseIterable, Sendable, Identifiable {
    // 39 pixel-locked seated, hand-drawn club sub-animation & silent click-reaction cels
    case blemmiSeatedRest = "blemmi_seated_rest"
    case blemmiReachScroll = "blemmi_reach_scroll"
    case blemmiReachClub = "blemmi_reach_club"
    case blemmiReachCup = "blemmi_reach_cup"

    case blemmiRead1 = "blemmi_read_1"
    case blemmiRead2 = "blemmi_read_2"
    case blemmiRead2b = "blemmi_read_2b"
    case blemmiRead3 = "blemmi_read_3"
    case blemmiRead3b = "blemmi_read_3b"
    case blemmiRead4 = "blemmi_read_4"
    case blemmiRead4b = "blemmi_read_4b"
    case blemmiRead5 = "blemmi_read_5"

    case blemmiClub1 = "blemmi_club_1"
    case blemmiClub1b = "blemmi_club_1b"
    case blemmiClub2 = "blemmi_club_2"
    case blemmiClub2b = "blemmi_club_2b"
    case blemmiClub3 = "blemmi_club_3"
    case blemmiClubWideR = "blemmi_club_wide_r"
    case blemmiClubWideMid = "blemmi_club_wide_mid"
    case blemmiClubWideL1 = "blemmi_club_wide_l1"
    case blemmiClubWideL2 = "blemmi_club_wide_l2"
    case blemmiClubTwirl1 = "blemmi_club_twirl_1"
    case blemmiClubTwirl2 = "blemmi_club_twirl_2"
    case blemmiClubTwirl3 = "blemmi_club_twirl_3"
    case blemmiClubTapUp = "blemmi_club_tap_up"
    case blemmiClubTapDown = "blemmi_club_tap_down"
    case blemmiClubShoulderMid = "blemmi_club_shoulder_mid"
    case blemmiClubShoulderRest = "blemmi_club_shoulder_rest"

    case blemmiCup1 = "blemmi_cup_1"
    case blemmiCup1b = "blemmi_cup_1b"
    case blemmiCup2 = "blemmi_cup_2"
    case blemmiCup2b = "blemmi_cup_2b"
    case blemmiCup3 = "blemmi_cup_3"

    case blemmiConjure1 = "blemmi_conjure_1"
    case blemmiConjure2 = "blemmi_conjure_2"
    case blemmiConcernedMid = "blemmi_concerned_mid"
    case blemmiConcernedUp = "blemmi_concerned_up"
    case blemmiShakeClub1 = "blemmi_shake_club_1"
    case blemmiShakeClub2 = "blemmi_shake_club_2"

    // 6 footline-locked drawn stout stand-up in-between cels (seated -> stout standing)
    case blemmiStand1 = "blemmi_stand_1"
    case blemmiStand2 = "blemmi_stand_2"
    case blemmiStand2b = "blemmi_stand_2b"
    case blemmiStand3b = "blemmi_stand_3b"
    case blemmiStand4 = "blemmi_stand_4"
    case blemmiStand5 = "blemmi_stand_5"

    // 4 pixel-locked standing-to-pointing & standing-to-alert transition cels
    case blemmiPointT1 = "blemmi_point_t1"
    case blemmiPointT2 = "blemmi_point_t2"
    case blemmiPointT3 = "blemmi_point_t3"
    case blemmiAlertMid = "blemmi_alert_mid"

    // 8 proportion-matched stout standing & exit Blemmi poses
    case blemmiDone = "blemmi_done"
    case blemmiWatching = "blemmi_watching"
    case blemmiPointing = "blemmi_pointing"
    case blemmiTorch = "blemmi_torch"
    case blemmiCharging = "blemmi_charging"
    case blemmiBrace = "blemmi_brace"
    case blemmiCartwheel1 = "blemmi_cartwheel_1"
    case blemmiCartwheel2 = "blemmi_cartwheel_2"

    // 2 High Gothic carrier Angel frames
    case angelCarry1 = "angel_carry_1"
    case angelCarry2 = "angel_carry_2"

    // 3 pixel-locked flickering medieval beeswax candle frames
    case candle1 = "candle_1"
    case candle2 = "candle_2"
    case candle3 = "candle_3"

    public var id: String { rawValue }

    /// Bundled PNG filename without extension.
    public var spriteName: String { rawValue }

    public var kind: CharacterKind {
        switch self {
        case .angelCarry1, .angelCarry2:
            return .angel
        case .candle1, .candle2, .candle3:
            return .candle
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
        case .blemmiRead2b, .blemmiRead3, .blemmiRead3b, .blemmiRead4, .blemmiRead4b, .blemmiRead5:
            return "Blemmi (Page Turn)"
        case .blemmiClub1, .blemmiClub1b, .blemmiClub2, .blemmiClub2b, .blemmiClub3,
             .blemmiClubWideR, .blemmiClubWideMid, .blemmiClubWideL1, .blemmiClubWideL2:
            return "Blemmi (Wide Club Swing)"
        case .blemmiClubTwirl1, .blemmiClubTwirl2, .blemmiClubTwirl3:
            return "Blemmi (Club Flourish)"
        case .blemmiClubTapUp, .blemmiClubTapDown:
            return "Blemmi (Club Tap)"
        case .blemmiClubShoulderMid, .blemmiClubShoulderRest:
            return "Blemmi (Shoulder Rest)"
        case .blemmiCup1, .blemmiCup1b, .blemmiCup2, .blemmiCup2b, .blemmiCup3:
            return "Blemmi (Warm Cup)"
        case .blemmiConjure1, .blemmiConjure2: return "Blemmi (Lighting Candle)"
        case .blemmiConcernedMid, .blemmiConcernedUp: return "Blemmi (Concerned)"
        case .blemmiShakeClub1, .blemmiShakeClub2: return "Blemmi (Club Shake)"
        case .blemmiStand1, .blemmiStand2, .blemmiStand2b, .blemmiStand3b, .blemmiStand4, .blemmiStand5:
            return "Blemmi (Standing Up)"
        case .blemmiPointT1, .blemmiPointT2, .blemmiPointT3:
            return "Blemmi (Club Handoff)"
        case .blemmiAlertMid: return "Blemmi (Hoist Club)"
        case .blemmiDone: return "Blemmi (Done)"
        case .blemmiWatching: return "Blemmi (Watching)"
        case .blemmiPointing: return "Blemmi (Pointing)"
        case .blemmiTorch: return "Blemmi (Lights Out)"
        case .blemmiCharging: return "Blemmi (Leaping)"
        case .blemmiBrace: return "Blemmi (Stack Base)"
        case .blemmiCartwheel1, .blemmiCartwheel2: return "Blemmi (Cartwheel)"
        case .angelCarry1, .angelCarry2: return "Carrier Angel"
        case .candle1, .candle2, .candle3: return "Beeswax Candle"
        }
    }

    /// Concise description for the Cast & Help gallery.
    public var note: String {
        switch self {
        case .blemmiSeatedRest:
            return "Canonical calm hub pose with book, club, and cup resting nearby."
        case .blemmiReachScroll, .blemmiRead1, .blemmiRead2, .blemmiRead2b,
             .blemmiRead3, .blemmiRead3b, .blemmiRead4, .blemmiRead4b, .blemmiRead5:
            return "Hand-drawn 8-cel page turn and settle with zero fade transitions."
        case .blemmiReachClub, .blemmiClub1, .blemmiClub1b, .blemmiClub2, .blemmiClub2b, .blemmiClub3,
             .blemmiClubWideR, .blemmiClubWideMid, .blemmiClubWideL1, .blemmiClubWideL2,
             .blemmiClubTwirl1, .blemmiClubTwirl2, .blemmiClubTwirl3,
             .blemmiClubTapUp, .blemmiClubTapDown, .blemmiClubShoulderMid, .blemmiClubShoulderRest:
            return "Hand-drawn club routines randomly mixing wide swings, overhead flourishes, ground taps, and shoulder rests."
        case .blemmiReachCup, .blemmiCup1, .blemmiCup1b, .blemmiCup2, .blemmiCup2b, .blemmiCup3:
            return "Drawn 9-cel warm clay cup lift, sip, and unhurried lower."
        case .blemmiConjure1, .blemmiConjure2:
            return "Sends glowing candle flames out to expand into beeswax candles."
        case .blemmiConcernedMid, .blemmiConcernedUp:
            return "Silent click reaction: looks straight up with wide concerned brows."
        case .blemmiShakeClub1, .blemmiShakeClub2:
            return "Silent click reaction: hoists and briskly shakes its knobby club."
        case .blemmiStand1, .blemmiStand2, .blemmiStand2b, .blemmiStand3b, .blemmiStand4, .blemmiStand5:
            return "Drawn 8-cel stout stand-up sequence matching seated Blemmi proportions."
        case .blemmiPointT1, .blemmiPointT2, .blemmiPointT3:
            return "Hand-drawn 5-cel transition passing the club to the shield hand and extending a pointing finger."
        case .blemmiAlertMid:
            return "Hand-drawn transition hoisting the wooden club aloft."
        case .blemmiDone:
            return "Stout Blemmi holding a laurel sprig when you return to your task."
        case .blemmiWatching:
            return "Stout Blemmi standing guard with club and riveted shield."
        case .blemmiPointing:
            return "Points sternly back toward your task with club tucked in shield hand."
        case .blemmiTorch:
            return "Candle-snuffer and taper. Dims the lights."
        case .blemmiCharging:
            return "Bounds briskly into stack formation."
        case .blemmiBrace:
            return "Stacks shoulder-to-shoulder into growing walls."
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return "Smoothly cartwheels off screen when you get back to work."
        case .angelCarry1, .angelCarry2:
            return "Swoops from the top of the screen to carry Blemmis away."
        case .candle1, .candle2, .candle3:
            return "Flickering beeswax taper in hammered brass chamberstick."
        }
    }

    /// Samples a slow, desynchronized seated activity for seated Blemmis (~7–10 min random switches).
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
            .blemmiRead3b,
            .blemmiClubWideL2,
            .blemmiClubTwirl2,
            .blemmiCup3,
            .blemmiStand2b,
            .blemmiWatching,
            .blemmiPointing,
            .blemmiBrace,
            .blemmiCartwheel1,
            .candle1,
            .angelCarry1
        ]
    }

    /// Terse goofy Blemmi-talk (never mean or shaming).
    public var quips: [String] {
        switch self {
        case .blemmiSeatedRest:
            return ["hmm.", "...", "mm."]
        case .blemmiReachScroll, .blemmiRead1, .blemmiRead2, .blemmiRead2b,
             .blemmiRead3, .blemmiRead3b, .blemmiRead4, .blemmiRead4b, .blemmiRead5:
            return ["hmm.", "skritch.", "flip.", "mm."]
        case .blemmiReachClub, .blemmiClub1, .blemmiClub1b, .blemmiClub2, .blemmiClub2b, .blemmiClub3,
             .blemmiClubWideR, .blemmiClubWideMid, .blemmiClubWideL1, .blemmiClubWideL2,
             .blemmiClubTwirl1, .blemmiClubTwirl2, .blemmiClubTwirl3,
             .blemmiClubTapUp, .blemmiClubTapDown, .blemmiClubShoulderMid, .blemmiClubShoulderRest:
            return ["fwoosh.", "whirl.", "bonk.", "tap tap."]
        case .blemmiReachCup, .blemmiCup1, .blemmiCup1b, .blemmiCup2, .blemmiCup2b, .blemmiCup3:
            return ["sipp.", "mm.", "warm.", "ah."]
        case .blemmiConjure1, .blemmiConjure2:
            return ["poof.", "light.", "cozy.", "more wax."]
        case .blemmiConcernedMid, .blemmiConcernedUp:
            return ["hmm?", "oi?", "uh..."]
        case .blemmiShakeClub1, .blemmiShakeClub2:
            return ["bonk?", "hrm!", "eh!"]
        case .blemmiStand1, .blemmiStand2, .blemmiStand2b, .blemmiStand3b, .blemmiStand4, .blemmiStand5:
            return ["hup.", "oof.", "up."]
        case .blemmiPointT1, .blemmiPointT2, .blemmiPointT3, .blemmiAlertMid:
            return ["oi.", "hup.", "yonder."]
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
        case .blemmiCartwheel1, .blemmiCartwheel2:
            return ["whee.", "fwoop.", "tumble.", "bye."]
        case .angelCarry1, .angelCarry2:
            return ["up.", "come along.", "down yon.", "aloft."]
        case .candle1, .candle2, .candle3:
            return ["flicker.", "warm."]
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
        "hup.",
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
