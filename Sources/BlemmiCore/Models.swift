import Foundation

/// How strictly a focus session enforces commitment.
public enum StrictnessMode: String, Codable, CaseIterable, Sendable, Identifiable {
    /// You can end early or add an app mid-session.
    case normal
    /// No early exit, no mid-session allowlist edits until the timer ends.
    case vow

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .normal: return "Normal"
        case .vow: return "Strict (Vow)"
        }
    }

    public var summary: String {
        switch self {
        case .normal: return "Can stop early."
        case .vow: return "No early exit until timer ends."
        }
    }
}

/// How Blemmi decides what counts as a distraction during a session.
public enum BlockingMode: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Primary mode: all apps are allowed, and listed distracting websites are blocked.
    case blockSites
    /// Traditional mode: only selected apps (plus macOS system apps) are allowed.
    case allowApps

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .blockSites: return "Block sites"
        case .allowApps: return "Allow apps"
        }
    }
}

/// An allowed macOS application identified by bundle ID.
public struct AllowedApp: Codable, Hashable, Sendable, Identifiable {
    public let bundleID: String
    public let name: String

    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// Configuration chosen before starting a focus session.
public struct SessionConfig: Codable, Equatable, Sendable {
    public var task: String
    public var durationSeconds: Int
    public var blockingMode: BlockingMode
    public var blockedDomains: [String]
    public var allowedApps: [AllowedApp]
    public var allowedDomains: [String]
    /// When false (default) in `allowApps` mode, an allowed browser can only visit `allowedDomains` if any are listed.
    /// When true, an allowed browser can visit any non-blocked website.
    public var allowAllSitesInAllowedBrowsers: Bool
    public var strictness: StrictnessMode
    public var playSounds: Bool
    public var dimScreenOnDistraction: Bool
    public var enabledScenarios: [BlockingScenario]
    public var enabledExits: [ExitChoreography]

    public init(
        task: String,
        durationSeconds: Int = 25 * 60,
        blockingMode: BlockingMode = .blockSites,
        blockedDomains: [String] = [],
        allowedApps: [AllowedApp] = [],
        allowedDomains: [String] = [],
        allowAllSitesInAllowedBrowsers: Bool = false,
        strictness: StrictnessMode = .normal,
        playSounds: Bool = true,
        dimScreenOnDistraction: Bool = true,
        enabledScenarios: [BlockingScenario] = BlockingScenario.allCases,
        enabledExits: [ExitChoreography] = ExitChoreography.allCases
    ) {
        self.task = task
        self.durationSeconds = max(60, durationSeconds)
        self.blockingMode = blockingMode
        self.blockedDomains = blockedDomains
        self.allowedApps = allowedApps
        self.allowedDomains = allowedDomains
        self.allowAllSitesInAllowedBrowsers = allowAllSitesInAllowedBrowsers
        self.strictness = strictness
        self.playSounds = playSounds
        self.dimScreenOnDistraction = dimScreenOnDistraction
        self.enabledScenarios = enabledScenarios
        self.enabledExits = enabledExits
    }

    /// True when the active session needs to inspect frontmost browser tab URLs.
    public var needsBrowserURLInspection: Bool {
        if !blockedDomains.isEmpty {
            return true
        }
        return blockingMode == .allowApps && !allowAllSitesInAllowedBrowsers && !allowedDomains.isEmpty
    }
}

/// Snapshot of what the user is currently looking at on macOS.
public struct ActiveContext: Equatable, Sendable {
    public let bundleID: String
    public let appName: String
    public let browserURL: String?

    public init(bundleID: String, appName: String, browserURL: String? = nil) {
        self.bundleID = bundleID
        self.appName = appName
        self.browserURL = browserURL
    }
}

/// Completed or ended session persisted to disk.
public struct SessionRecord: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let task: String
    public let startedAt: Date
    public let endedAt: Date
    public let plannedSeconds: Int
    public let focusedSeconds: Int
    public let distractedSeconds: Int
    public let distractionCount: Int
    public let completedFullDuration: Bool
    public let strictness: StrictnessMode

    public init(
        id: UUID = UUID(),
        task: String,
        startedAt: Date,
        endedAt: Date,
        plannedSeconds: Int,
        focusedSeconds: Int,
        distractedSeconds: Int,
        distractionCount: Int,
        completedFullDuration: Bool,
        strictness: StrictnessMode
    ) {
        self.id = id
        self.task = task
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedSeconds = plannedSeconds
        self.focusedSeconds = focusedSeconds
        self.distractedSeconds = distractedSeconds
        self.distractionCount = distractionCount
        self.completedFullDuration = completedFullDuration
        self.strictness = strictness
    }

    public var totalTrackedSeconds: Int {
        focusedSeconds + distractedSeconds
    }

    /// Percentage of tracked time spent on allowed apps/sites (0...100).
    public var focusPercentage: Int {
        let total = totalTrackedSeconds
        guard total > 0 else { return 100 }
        return Int((Double(focusedSeconds) / Double(total) * 100.0).rounded())
    }
}

/// Aggregated statistics over recorded sessions.
public struct FocusStats: Equatable, Sendable {
    public let totalSessions: Int
    public let completedSessions: Int
    public let totalFocusedSeconds: Int
    public let totalDistractedSeconds: Int
    public let totalDistractionsRepelled: Int
    public let averageFocusPercentage: Int

    public init(records: [SessionRecord]) {
        self.totalSessions = records.count
        self.completedSessions = records.filter(\.completedFullDuration).count
        self.totalFocusedSeconds = records.reduce(0) { $0 + $1.focusedSeconds }
        self.totalDistractedSeconds = records.reduce(0) { $0 + $1.distractedSeconds }
        self.totalDistractionsRepelled = records.reduce(0) { $0 + $1.distractionCount }
        let total = totalFocusedSeconds + totalDistractedSeconds
        if total > 0 {
            self.averageFocusPercentage = Int((Double(totalFocusedSeconds) / Double(total) * 100.0).rounded())
        } else {
            self.averageFocusPercentage = 100
        }
    }

    public var totalFocusedMinutes: Int {
        totalFocusedSeconds / 60
    }
}
