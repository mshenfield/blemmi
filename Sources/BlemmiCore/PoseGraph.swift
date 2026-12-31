import Foundation

/// Canonical hub poses in Blemmi's seamless animation transition graph.
/// Every 12-16 fps loop, bridge clip, and click reaction starts and ends on a hub pose,
/// preventing visual jumps between states.
public enum PoseNode: String, Codable, CaseIterable, Sendable {
    case seatedRest
    case reading
    case clubSwing
    case cupSip
    case standingIdle

    public init(activity: SeatedActivity) {
        switch activity {
        case .reading: self = .reading
        case .clubSwing: self = .clubSwing
        case .cupSip: self = .cupSip
        }
    }
}

/// Interactive click reactions wired directly into the Hub-Pose Transition Graph.
public enum ClickReactionKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case lookUpConcerned
    case shakeClub
    case snuffCandle

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .lookUpConcerned: return "Look up concerned"
        case .shakeClub: return "Shake club"
        case .snuffCandle: return "Snuff candle"
        }
    }

    /// Hub pose that this reaction starts and ends on.
    public var hubNode: PoseNode {
        switch self {
        case .lookUpConcerned, .snuffCandle:
            return .seatedRest
        case .shakeClub:
            return .clubSwing
        }
    }

    public var clip: AnimationClipID {
        switch self {
        case .lookUpConcerned: return .reactConcerned
        case .shakeClub: return .reactShakeClub
        case .snuffCandle: return .reactSnuffCandle
        }
    }

    public var quips: [String] {
        switch self {
        case .lookUpConcerned: return ["hmm?", "oi?", "uh...", "wuh?"]
        case .shakeClub: return ["bonk?", "hrm!", "eh!", "shoo."]
        case .snuffCandle: return ["pffft.", "snuff.", "hush.", "poof."]
        }
    }
}

/// 12-16 fps optical-flow sprite-sheet clip bundled under `Sprites/Clips/<rawValue>.png`.
/// Each strip stores `frameCount` square `256x256` RGBA frames side-by-side horizontally.
public enum AnimationClipID: String, Codable, CaseIterable, Identifiable, Sendable {
    case loopReading = "clip_loop_reading"
    case loopClub = "clip_loop_club"
    case loopCup = "clip_loop_cup"
    case bridgeRestToRead = "clip_bridge_rest_read"
    case bridgeRestToClub = "clip_bridge_rest_club"
    case bridgeRestToCup = "clip_bridge_rest_cup"
    case bridgeRestToStand = "clip_bridge_rest_stand"
    case reactConcerned = "clip_react_concerned"
    case reactShakeClub = "clip_react_shake_club"
    case reactSnuffCandle = "clip_react_snuff_candle"

    public var id: String { rawValue }

    /// Exact frame count packed horizontally in the PNG sprite strip.
    public var frameCount: Int {
        switch self {
        case .loopReading: return 22
        case .loopClub: return 24
        case .loopCup: return 24
        case .bridgeRestToRead: return 9
        case .bridgeRestToClub: return 9
        case .bridgeRestToCup: return 9
        case .bridgeRestToStand: return 11
        case .reactConcerned: return 19
        case .reactShakeClub: return 18
        case .reactSnuffCandle: return 23
        }
    }

    /// Native playback frame rate (12-16 fps for authentic fluid hand-drawn motion).
    public var fps: Double {
        switch self {
        case .loopReading: return 12.0
        case .loopClub: return 16.0
        case .loopCup: return 12.0
        case .bridgeRestToRead, .bridgeRestToClub, .bridgeRestToCup, .bridgeRestToStand:
            return 16.0
        case .reactConcerned, .reactShakeClub, .reactSnuffCandle:
            return 16.0
        }
    }

    public var duration: Double {
        Double(frameCount) / fps
    }

    /// Starting canonical hub pose of the clip when played forward.
    public var startNode: PoseNode {
        switch self {
        case .loopReading: return .reading
        case .loopClub: return .clubSwing
        case .loopCup: return .cupSip
        case .bridgeRestToRead, .bridgeRestToClub, .bridgeRestToCup, .bridgeRestToStand:
            return .seatedRest
        case .reactConcerned, .reactSnuffCandle:
            return .seatedRest
        case .reactShakeClub:
            return .clubSwing
        }
    }

    /// Ending canonical hub pose of the clip when played forward.
    public var endNode: PoseNode {
        switch self {
        case .loopReading: return .reading
        case .loopClub: return .clubSwing
        case .loopCup: return .cupSip
        case .bridgeRestToRead: return .reading
        case .bridgeRestToClub: return .clubSwing
        case .bridgeRestToCup: return .cupSip
        case .bridgeRestToStand: return .standingIdle
        case .reactConcerned, .reactSnuffCandle: return .seatedRest
        case .reactShakeClub: return .clubSwing
        }
    }

    public static func loopClip(for node: PoseNode) -> AnimationClipID? {
        switch node {
        case .reading: return .loopReading
        case .clubSwing: return .loopClub
        case .cupSip: return .loopCup
        case .seatedRest, .standingIdle: return nil
        }
    }

    public static func bridgeFromSeatedRest(to node: PoseNode) -> AnimationClipID? {
        switch node {
        case .reading: return .bridgeRestToRead
        case .clubSwing: return .bridgeRestToClub
        case .cupSip: return .bridgeRestToCup
        case .standingIdle: return .bridgeRestToStand
        case .seatedRest: return nil
        }
    }
}

/// Identifies a specific rendered frame inside a 12-16 fps sprite-sheet clip.
public struct AnimationFrame: Equatable, Sendable {
    public let clip: AnimationClipID
    public let frameIndex: Int

    public init(clip: AnimationClipID, frameIndex: Int) {
        self.clip = clip
        self.frameIndex = max(0, min(clip.frameCount - 1, frameIndex))
    }
}

/// A scheduled edge traversal or reaction clip in the Hub-Pose Graph.
public struct QueuedClipSegment: Equatable, Sendable {
    public let clip: AnimationClipID
    public let reversed: Bool
    public let targetNode: PoseNode
    public let reaction: ClickReactionKind?

    public init(
        clip: AnimationClipID,
        reversed: Bool = false,
        targetNode: PoseNode,
        reaction: ClickReactionKind? = nil
    ) {
        self.clip = clip
        self.reversed = reversed
        self.targetNode = targetNode
        self.reaction = reaction
    }
}

/// Deterministic Hub-Pose Transition Graph player running at 12-16 fps.
/// Guarantees every transition between calm activities, standing up/crouching, and click reactions
/// traverses explicit bridge clips through `.seatedRest` with zero teleporting or popping.
public struct PoseGraphPlayer: Equatable, Sendable {
    public private(set) var currentNode: PoseNode
    public private(set) var desiredNode: PoseNode
    public private(set) var activeSegment: QueuedClipSegment? = nil
    public private(set) var queuedSegments: [QueuedClipSegment] = []
    public private(set) var segmentElapsed: Double = 0.0
    public private(set) var loopElapsed: Double = 0.0
    public private(set) var loopPauseRemaining: Double = 0.0
    public private(set) var activeReaction: ClickReactionKind? = nil

    public init(initialNode: PoseNode = .reading) {
        self.currentNode = initialNode
        self.desiredNode = initialNode
    }

    /// True while playing any bridge transition or click reaction clip.
    public var isTransitioningOrReacting: Bool {
        activeSegment != nil || !queuedSegments.isEmpty
    }

    /// Computes the exact shortest bridge sequence between any two hub poses through `.seatedRest`.
    public static func path(from start: PoseNode, to end: PoseNode) -> [QueuedClipSegment] {
        guard start != end else { return [] }
        var segments: [QueuedClipSegment] = []
        if start != .seatedRest, let exitBridge = AnimationClipID.bridgeFromSeatedRest(to: start) {
            segments.append(QueuedClipSegment(clip: exitBridge, reversed: true, targetNode: .seatedRest))
        }
        if end != .seatedRest, let enterBridge = AnimationClipID.bridgeFromSeatedRest(to: end) {
            segments.append(QueuedClipSegment(clip: enterBridge, reversed: false, targetNode: end))
        }
        return segments
    }

    /// Smoothly transitions to `target` via the Hub-Pose Graph (preserving any in-flight reaction).
    public mutating func setDesiredNode(_ target: PoseNode) {
        guard desiredNode != target else { return }
        desiredNode = target

        // If a click reaction is currently playing, re-route the return path after the reaction finishes
        if activeReaction != nil {
            if let reactionIdx = queuedSegments.firstIndex(where: { $0.reaction != nil }) {
                let reactionSeg = queuedSegments[reactionIdx]
                let prefix = Array(queuedSegments[...reactionIdx])
                queuedSegments = prefix + Self.path(from: reactionSeg.targetNode, to: target)
            } else if let seg = activeSegment {
                queuedSegments = Self.path(from: seg.targetNode, to: target)
            }
            return
        }

        // Re-plan cleanly from the end of the currently active segment (or currentNode)
        let anchor = activeSegment?.targetNode ?? currentNode
        queuedSegments = Self.path(from: anchor, to: target)
        if activeSegment == nil {
            popNextSegmentIfNeeded()
        }
    }

    /// Plays a click reaction seamlessly from the current pose, then returns cleanly to `desiredNode`.
    public mutating func triggerReaction(_ reaction: ClickReactionKind) {
        let anchor = activeSegment?.targetNode ?? currentNode
        var plan: [QueuedClipSegment] = []
        plan.append(contentsOf: Self.path(from: anchor, to: reaction.hubNode))
        plan.append(QueuedClipSegment(
            clip: reaction.clip,
            reversed: false,
            targetNode: reaction.hubNode,
            reaction: reaction
        ))
        plan.append(contentsOf: Self.path(from: reaction.hubNode, to: desiredNode))

        queuedSegments = plan
        activeReaction = reaction
        if activeSegment == nil {
            popNextSegmentIfNeeded()
        }
    }

    /// Resets immediately to a clean hub pose.
    public mutating func reset(to node: PoseNode = .reading) {
        currentNode = node
        desiredNode = node
        activeSegment = nil
        queuedSegments.removeAll()
        segmentElapsed = 0.0
        loopElapsed = 0.0
        loopPauseRemaining = 0.0
        activeReaction = nil
    }

    /// Advances the 12-16 fps graph clock by `dt` seconds.
    public mutating func step(dt: Double) {
        guard dt > 0 else { return }

        if let seg = activeSegment {
            segmentElapsed += dt
            if segmentElapsed >= seg.clip.duration {
                currentNode = seg.targetNode
                let leftover = segmentElapsed - seg.clip.duration
                activeSegment = nil
                segmentElapsed = 0.0
                if seg.reaction != nil && !queuedSegments.contains(where: { $0.reaction != nil }) {
                    activeReaction = nil
                }
                popNextSegmentIfNeeded()
                if activeSegment == nil {
                    loopElapsed = leftover
                    loopPauseRemaining = 0.0
                }
            }
            return
        }

        if !queuedSegments.isEmpty {
            popNextSegmentIfNeeded()
            return
        }

        // Steady-state laconic loop playback on current hub node
        guard let loopClip = AnimationClipID.loopClip(for: currentNode) else {
            return
        }

        if loopPauseRemaining > 0 {
            loopPauseRemaining = max(0.0, loopPauseRemaining - dt)
            return
        }

        loopElapsed += dt
        if loopElapsed >= loopClip.duration {
            loopElapsed = 0.0
            // Calm, laconic hold between cycles so Blemmi doesn't look frantic
            switch currentNode {
            case .reading: loopPauseRemaining = 1.6
            case .clubSwing: loopPauseRemaining = 0.35
            case .cupSip: loopPauseRemaining = 1.4
            default: loopPauseRemaining = 0.0
            }
        }
    }

    /// Samples the current 12-16 fps clip frame (returns `nil` only when standing fully idle on `.standingIdle`
    /// where `EscalationEngine` chooses pointing/watching/charging alert poses).
    public var currentFrame: AnimationFrame? {
        if let seg = activeSegment {
            let progress = max(0.0, min(0.9999, segmentElapsed / seg.clip.duration))
            let rawIdx = Int(progress * Double(seg.clip.frameCount))
            let idx = seg.reversed ? (seg.clip.frameCount - 1 - rawIdx) : rawIdx
            return AnimationFrame(clip: seg.clip, frameIndex: idx)
        }

        if let loopClip = AnimationClipID.loopClip(for: currentNode) {
            if loopPauseRemaining > 0 {
                return AnimationFrame(clip: loopClip, frameIndex: 0)
            }
            let progress = max(0.0, min(0.9999, loopElapsed / loopClip.duration))
            let idx = Int(progress * Double(loopClip.frameCount))
            return AnimationFrame(clip: loopClip, frameIndex: idx)
        }

        return nil
    }

    /// Normalized standing progress (`0.0` seated, `1.0` standing) derived directly from the graph bridge.
    public var standProgress: Double {
        if let seg = activeSegment, seg.clip == .bridgeRestToStand {
            let p = max(0.0, min(1.0, segmentElapsed / seg.clip.duration))
            return seg.reversed ? (1.0 - p) : p
        }
        return currentNode == .standingIdle ? 1.0 : 0.0
    }

    private mutating func popNextSegmentIfNeeded() {
        guard activeSegment == nil, !queuedSegments.isEmpty else { return }
        activeSegment = queuedSegments.removeFirst()
        segmentElapsed = 0.0
    }
}
