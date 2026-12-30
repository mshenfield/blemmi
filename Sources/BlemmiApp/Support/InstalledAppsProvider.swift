import AppKit
import BlemmiCore

/// Represents a macOS application selectable in the allowlist picker.
struct DiscoveredApp: Identifiable, Hashable, Sendable {
    let bundleID: String
    let name: String
    let bundleURL: URL
    let isRunning: Bool

    var id: String { bundleID }

    var asAllowedApp: AllowedApp {
        AllowedApp(bundleID: bundleID, name: name)
    }

    @MainActor
    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: bundleURL.path)
    }
}

/// Discovers currently running regular apps and installed macOS applications.
enum InstalledAppsProvider {
    @MainActor
    static func discoverApps() -> [DiscoveredApp] {
        var byBundleID: [String: DiscoveredApp] = [:]

        // 1. Currently running user-facing apps first
        for running in NSWorkspace.shared.runningApplications {
            guard running.activationPolicy == .regular,
                  let bundleID = running.bundleIdentifier,
                  let url = running.bundleURL,
                  !DistractionEvaluator.systemExemptBundleIDs.contains(bundleID) else {
                continue
            }
            let name = running.localizedName ?? url.deletingPathExtension().lastPathComponent
            byBundleID[bundleID] = DiscoveredApp(
                bundleID: bundleID,
                name: name,
                bundleURL: url,
                isRunning: true
            )
        }

        // 2. Installed apps from standard macOS application directories
        let searchDirs: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        ]

        let fm = FileManager.default
        for dir in searchDirs {
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }
            for item in items where item.pathExtension == "app" {
                guard let bundle = Bundle(url: item),
                      let bundleID = bundle.bundleIdentifier,
                      !DistractionEvaluator.systemExemptBundleIDs.contains(bundleID),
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
                    isRunning: false
                )
            }
        }

        return byBundleID.values.sorted { lhs, rhs in
            if lhs.isRunning != rhs.isRunning {
                return lhs.isRunning
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}
