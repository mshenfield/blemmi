import AppKit
import BlemmiCore

/// Sort order for the Allowed Apps picker.
enum AppSortOrder: String, CaseIterable, Identifiable, Sendable {
    case recentlyUsed = "Recent"
    case alphabetical = "A–Z"

    var id: String { rawValue }
}

/// Represents a macOS application selectable in the allowlist picker.
struct DiscoveredApp: Identifiable, Hashable, Sendable {
    let bundleID: String
    let name: String
    let bundleURL: URL
    let isRunning: Bool
    let lastUsedDate: Date

    var id: String { bundleID }

    var asAllowedApp: AllowedApp {
        AllowedApp(bundleID: bundleID, name: name)
    }

    @MainActor
    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: bundleURL.path)
    }
}

/// Discovers currently running and installed user macOS applications (excluding always-allowed system utilities).
enum InstalledAppsProvider {
    @MainActor
    static func discoverApps() -> [DiscoveredApp] {
        var byBundleID: [String: DiscoveredApp] = [:]
        let now = Date()

        // 1. Currently running user-facing apps first
        for running in NSWorkspace.shared.runningApplications {
            guard running.activationPolicy == .regular,
                  let bundleID = running.bundleIdentifier,
                  let url = running.bundleURL,
                  !DistractionEvaluator.isSystemExempt(bundleID: bundleID),
                  !isSystemUtilityPath(url) else {
                continue
            }
            let name = running.localizedName ?? url.deletingPathExtension().lastPathComponent
            let accessDate = max(lastAccessDate(for: url), running.isActive ? now : now.addingTimeInterval(-60))
            byBundleID[bundleID] = DiscoveredApp(
                bundleID: bundleID,
                name: name,
                bundleURL: url,
                isRunning: true,
                lastUsedDate: accessDate
            )
        }

        // 2. Installed apps from standard macOS application directories (excluding /System/Applications/Utilities)
        let searchDirs: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        ]

        let fm = FileManager.default
        for dir in searchDirs {
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.contentAccessDateKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }
            for item in items where item.pathExtension == "app" {
                guard !isSystemUtilityPath(item),
                      let bundle = Bundle(url: item),
                      let bundleID = bundle.bundleIdentifier,
                      !DistractionEvaluator.isSystemExempt(bundleID: bundleID),
                      byBundleID[bundleID] == nil else {
                    continue
                }
                let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? item.deletingPathExtension().lastPathComponent
                byBundleID[bundleID] = DiscoveredApp(
                    bundleID: bundleID,
                    name: name,
                    bundleURL: item,
                    isRunning: false,
                    lastUsedDate: lastAccessDate(for: item)
                )
            }
        }

        return Array(byBundleID.values)
    }

    private static func isSystemUtilityPath(_ url: URL) -> Bool {
        let path = url.path
        return path.hasPrefix("/System/Applications/Utilities/")
            || path.hasPrefix("/System/Library/")
    }

    private static func lastAccessDate(for url: URL) -> Date {
        if let vals = try? url.resourceValues(forKeys: [.contentAccessDateKey, .contentModificationDateKey]) {
            if let access = vals.contentAccessDate {
                return access
            }
            if let mod = vals.contentModificationDate {
                return mod
            }
        }
        return .distantPast
    }
}
