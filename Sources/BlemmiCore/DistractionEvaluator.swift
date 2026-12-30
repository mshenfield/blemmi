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
    /// Bundle IDs that are always ignored so Blemmi never locks you out of system UI or itself.
    public static let systemExemptBundleIDs: Set<String> = [
        "com.blemmi.app",
        "com.apple.loginwindow",
        "com.apple.SecurityAgent",
        "com.apple.UserNotificationCenter",
        "com.apple.Spotlight",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui"
    ]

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

    /// Checks whether `host` matches an allowed domain entry (exact match or subdomain match).
    public static func host(_ host: String, matchesAllowedDomain allowed: String) -> Bool {
        guard let normHost = normalizeDomain(host),
              let normAllowed = normalizeDomain(allowed) else {
            return false
        }
        if normHost == normAllowed { return true }
        return normHost.hasSuffix(".\(normAllowed)")
    }

    public func evaluate(context: ActiveContext, config: SessionConfig) -> EvaluationResult {
        if Self.systemExemptBundleIDs.contains(context.bundleID) {
            return .allowed
        }

        let allowedBundleIDs = Set(config.allowedApps.map(\.bundleID))
        let isBrowser = SupportedBrowser.isKnownBrowser(bundleID: context.bundleID)

        // If the app itself isn't in allowedApps:
        // Exception: if user added allowedDomains and didn't explicitly check a browser,
        // we still require the browser to be allowed, UNLESS allowedApps is empty and allowedDomains is non-empty.
        let browserAllowedImplicitly = isBrowser && config.allowedApps.isEmpty && !config.allowedDomains.isEmpty
        guard allowedBundleIDs.contains(context.bundleID) || browserAllowedImplicitly else {
            return .distracted(reason: .disallowedApp(appName: context.appName))
        }

        // Non-browser allowed app: immediately allowed.
        guard isBrowser else {
            return .allowed
        }

        // Browser is allowed: if user allows all sites in allowed browsers, we're done.
        if config.allowAllSitesInAllowedBrowsers {
            return .allowed
        }

        // If user allowed a browser and listed NO specific domains, treat browser as fully allowed
        // so someone picking "Safari" without filling domains isn't falsely blocked.
        if config.allowedDomains.isEmpty {
            return .allowed
        }

        // Check active tab URL host against allowedDomains.
        guard let activeHost = Self.extractHost(from: context.browserURL) else {
            // New tab / blank page or permission unavailable: don't punish empty new-tab transitions.
            if let raw = context.browserURL?.lowercased(),
               raw.hasPrefix("about:") || raw.hasPrefix("chrome://newtab") || raw.hasPrefix("favorites://") || raw.isEmpty {
                return .allowed
            }
            if context.browserURL == nil {
                // Browser Automation permission not granted or no window open: allow gracefully.
                return .allowed
            }
            return .distracted(reason: .unknownSiteInBrowser(appName: context.appName))
        }

        let matchesAny = config.allowedDomains.contains { allowed in
            Self.host(activeHost, matchesAllowedDomain: allowed)
        }

        if matchesAny {
            return .allowed
        } else {
            return .distracted(reason: .disallowedSite(appName: context.appName, domain: activeHost))
        }
    }
}
