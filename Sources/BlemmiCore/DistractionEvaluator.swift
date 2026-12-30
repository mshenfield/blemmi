import Foundation

/// Outcome of evaluating the user's current foreground app and browser URL.
public enum EvaluationResult: Equatable, Sendable {
    case allowed
    case distracted(reason: DistractionReason)

    public var isDistracted: Bool {
        if case .distracted = self { return true }
        return false
    }
}

public enum DistractionReason: Equatable, Sendable {
    case disallowedApp(appName: String)
    case disallowedSite(appName: String, domain: String)
    case unknownSiteInBrowser(appName: String)

    public var shortLabel: String {
        switch self {
        case .disallowedApp(let appName):
            return appName
        case .disallowedSite(_, let domain):
            return domain
        case .unknownSiteInBrowser(let appName):
            return appName
        }
    }
}

/// Known macOS browser bundle identifiers supported for tab-level URL checks.
public enum SupportedBrowser: String, CaseIterable, Sendable {
    case safari = "com.apple.Safari"
    case chrome = "com.google.Chrome"
    case chromeBeta = "com.google.Chrome.beta"
    case chromeCanary = "com.google.Chrome.canary"
    case arc = "company.thebrowser.Browser"
    case brave = "com.brave.Browser"
    case edge = "com.microsoft.edgemac"
    case vivaldi = "com.vivaldi.Vivaldi"
    case orion = "com.kagi.kagimacOS"
    case chromium = "org.chromium.Chromium"
    case opera = "com.operasoftware.Opera"

    public static let allBundleIDs: Set<String> = Set(allCases.map(\.rawValue))

    public static func isKnownBrowser(bundleID: String) -> Bool {
        allBundleIDs.contains(bundleID)
    }

    public var usesSafariAppleScript: Bool {
        self == .safari || self == .orion
    }
}

/// Pure evaluator deciding whether an active desktop context is on-task or a distraction.
public struct DistractionEvaluator: Sendable {
    /// Bundle IDs of macOS system UI, utilities, and OS apps that are always allowed and hidden from the picker.
    public static let systemExemptBundleIDs: Set<String> = [
        "com.blemmi.app",
        "com.apple.finder",
        "com.apple.loginwindow",
        "com.apple.SecurityAgent",
        "com.apple.UserNotificationCenter",
        "com.apple.Spotlight",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui",
        "com.apple.systempreferences",
        "com.apple.SystemSettings",
        "com.apple.Passwords",
        "com.apple.ActivityMonitor",
        "com.apple.SystemProfiler",
        "com.apple.DiskUtility",
        "com.apple.keychainaccess",
        "com.apple.Console",
        "com.apple.audio.AudioMIDISetup",
        "com.apple.ColorSyncUtility",
        "com.apple.DigitalColorMeter",
        "com.apple.BluetoothFileExchange",
        "com.apple.ScreenSharing",
        "com.apple.screencaptureui",
        "com.apple.VoiceOverUtility",
        "com.apple.MigrateAssistant",
        "com.apple.bootcampassistant",
        "com.apple.airport.airportutility",
        "com.apple.DirectoryUtility",
        "com.apple.printcenter",
        "com.apple.Siri",
        "com.apple.exposelauncher",
        "com.apple.launchpad.launcher",
        "com.apple.backup.launcher",
        "com.apple.archiveutility",
        "com.apple.installer",
        "com.apple.FontBook",
        "com.apple.Image_Capture",
        "com.apple.Automator",
        "com.apple.shortcuts",
        "com.apple.ScriptEditor2",
        "com.apple.grapher",
        "com.apple.calculator",
        "com.apple.Dictionary",
        "com.apple.clock",
        "com.apple.TextEdit",
        "com.apple.Preview",
        "com.apple.QuickTimePlayerX",
        "com.apple.ScreenContinuityShell"
    ]

    public static func isSystemExempt(bundleID: String) -> Bool {
        if systemExemptBundleIDs.contains(bundleID) {
            return true
        }
        return bundleID.hasPrefix("com.apple.CoreServices")
            || bundleID.hasPrefix("com.apple.preference.")
            || bundleID.hasPrefix("com.apple.systempreferences")
    }

    public init() {}

    /// Normalizes a user-entered domain or URL string into a lowercase bare host (e.g. "docs.google.com").
    public static func normalizeDomain(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }

        let candidate: String
        if trimmed.contains("://") {
            candidate = trimmed
        } else {
            candidate = "https://\(trimmed)"
        }

        guard let components = URLComponents(string: candidate),
              let host = components.host,
              !host.isEmpty else {
            return nil
        }

        let stripped = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        // Reject hosts without a dot unless localhost
        if stripped != "localhost" && !stripped.contains(".") {
            return nil
        }
        return stripped
    }

    /// Extracts the normalized host from a browser URL string.
    public static func extractHost(from urlString: String?) -> String? {
        guard let urlString = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else {
            return nil
        }
        // Internal browser pages (about:blank, chrome://newtab, favorites://)
        let lower = urlString.lowercased()
        if lower.hasPrefix("about:") || lower.hasPrefix("chrome://") || lower.hasPrefix("edge://") || lower.hasPrefix("arc://") || lower.hasPrefix("favorites://") {
            return nil
        }
        return normalizeDomain(urlString)
    }

    /// Checks whether `host` matches a configured domain entry (exact match or subdomain match).
    public static func host(_ host: String, matchesDomain domain: String) -> Bool {
        guard let normHost = normalizeDomain(host),
              let normDomain = normalizeDomain(domain) else {
            return false
        }
        if normHost == normDomain { return true }
        return normHost.hasSuffix(".\(normDomain)")
    }

    /// Alias kept for existing callers checking domain allowlists.
    public static func host(_ host: String, matchesAllowedDomain allowed: String) -> Bool {
        Self.host(host, matchesDomain: allowed)
    }

    public func evaluate(context: ActiveContext, config: SessionConfig) -> EvaluationResult {
        if Self.isSystemExempt(bundleID: context.bundleID) {
            return .allowed
        }

        let isBrowser = SupportedBrowser.isKnownBrowser(bundleID: context.bundleID)

        switch config.blockingMode {
        case .blockSites:
            // Primary mode: all apps are allowed; only listed distracting websites trigger Blemmi.
            guard isBrowser, !config.blockedDomains.isEmpty else {
                return .allowed
            }
            guard let activeHost = Self.extractHost(from: context.browserURL) else {
                return .allowed
            }
            let isBlocked = config.blockedDomains.contains { blocked in
                Self.host(activeHost, matchesDomain: blocked)
            }
            if isBlocked {
                return .distracted(reason: .disallowedSite(appName: context.appName, domain: activeHost))
            }
            return .allowed

        case .allowApps:
            let allowedBundleIDs = Set(config.allowedApps.map(\.bundleID))

            // If the app itself isn't in allowedApps:
            // Exception: if user added allowedDomains and didn't explicitly check a browser,
            // allow browsers implicitly when allowedApps is empty and allowedDomains is non-empty.
            let browserAllowedImplicitly = isBrowser && config.allowedApps.isEmpty && !config.allowedDomains.isEmpty
            guard allowedBundleIDs.contains(context.bundleID) || browserAllowedImplicitly else {
                return .distracted(reason: .disallowedApp(appName: context.appName))
            }

            // Non-browser allowed app: immediately allowed.
            guard isBrowser else {
                return .allowed
            }

            // Blocked sites still apply inside allowed browsers.
            if !config.blockedDomains.isEmpty,
               let activeHost = Self.extractHost(from: context.browserURL),
               config.blockedDomains.contains(where: { Self.host(activeHost, matchesDomain: $0) }) {
                return .distracted(reason: .disallowedSite(appName: context.appName, domain: activeHost))
            }

            // If user allows all sites in allowed browsers or listed no allowedDomains, permit non-blocked tabs.
            if config.allowAllSitesInAllowedBrowsers || config.allowedDomains.isEmpty {
                return .allowed
            }

            // Check active tab URL host against allowedDomains.
            guard let activeHost = Self.extractHost(from: context.browserURL) else {
                if let raw = context.browserURL?.lowercased(),
                   raw.hasPrefix("about:") || raw.hasPrefix("chrome://newtab") || raw.hasPrefix("favorites://") || raw.isEmpty {
                    return .allowed
                }
                if context.browserURL == nil {
                    return .allowed
                }
                return .distracted(reason: .unknownSiteInBrowser(appName: context.appName))
            }

            let matchesAny = config.allowedDomains.contains { allowed in
                Self.host(activeHost, matchesDomain: allowed)
            }

            if matchesAny {
                return .allowed
            } else {
                return .distracted(reason: .disallowedSite(appName: context.appName, domain: activeHost))
            }
        }
    }
}
