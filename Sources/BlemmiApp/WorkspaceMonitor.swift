import AppKit
import Foundation
import BlemmiCore

/// Reads the frontmost macOS application and, for supported browsers, the active tab URL.
@MainActor
final class WorkspaceMonitor {
    private var appSwitchObserver: NSObjectProtocol?
    private(set) var lastKnownAutomationDenied: Bool = false

    func startObservingAppSwitches(onSwitch: @escaping @MainActor @Sendable () -> Void) {
        stopObservingAppSwitches()
        appSwitchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                onSwitch()
            }
        }
    }

    func stopObservingAppSwitches() {
        if let observer = appSwitchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            appSwitchObserver = nil
        }
    }

    /// Captures the currently active application and (when applicable) active browser tab URL.
    func captureActiveContext(shouldInspectBrowserURL: Bool) -> ActiveContext? {
        guard let front = NSWorkspace.shared.frontmostApplication,
              let bundleID = front.bundleIdentifier else {
            return nil
        }
        let appName = front.localizedName ?? bundleID

        var urlString: String? = nil
        if shouldInspectBrowserURL, let browser = SupportedBrowser(rawValue: bundleID) {
            let result = readActiveTabURL(for: browser)
            urlString = result.url
            if result.permissionDenied {
                lastKnownAutomationDenied = true
            } else if result.url != nil {
                lastKnownAutomationDenied = false
            }
        }

        return ActiveContext(bundleID: bundleID, appName: appName, browserURL: urlString)
    }

    /// Brings the first running allowed app to the front so the user can return to work in one click.
    func activatePreferredAllowedApp(from allowedApps: [AllowedApp]) -> Bool {
        let allowedIDs = Set(allowedApps.map(\.bundleID))
        for running in NSWorkspace.shared.runningApplications {
            if let bid = running.bundleIdentifier, allowedIDs.contains(bid) {
                return running.activate()
            }
        }
        // Fallback: launch the first allowed app by bundle ID if not running
        if let first = allowedApps.first,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: first.bundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            return true
        }
        return false
    }

    /// Triggers a benign AppleScript check on running browsers so macOS shows the Automation prompt on demand.
    func probeBrowserAutomationPermission() -> Bool {
        let runningBrowsers = NSWorkspace.shared.runningApplications.compactMap { app -> SupportedBrowser? in
            guard let bid = app.bundleIdentifier else { return nil }
            return SupportedBrowser(rawValue: bid)
        }
        guard let browser = runningBrowsers.first else {
            return true
        }
        let result = readActiveTabURL(for: browser)
        lastKnownAutomationDenied = result.permissionDenied
        return !result.permissionDenied
    }

    private func readActiveTabURL(for browser: SupportedBrowser) -> (url: String?, permissionDenied: Bool) {
        let scriptSource: String
        if browser.usesSafariAppleScript {
            scriptSource = """
            tell application id "\(browser.rawValue)"
                if (count of windows) > 0 then
                    return URL of current tab of front window
                end if
            end tell
            """
        } else {
            scriptSource = """
            tell application id "\(browser.rawValue)"
                if (count of windows) > 0 then
                    return URL of active tab of front window
                end if
            end tell
            """
        }

        guard let appleScript = NSAppleScript(source: scriptSource) else {
            return (nil, false)
        }
        var errorDict: NSDictionary?
        let output = appleScript.executeAndReturnError(&errorDict)
        if let errorDict {
            // -1743 = errAEEventNotPermitted (Automation permission denied by user / not yet granted)
            let code = (errorDict[NSAppleScript.errorNumber] as? Int) ?? 0
            return (nil, code == -1743)
        }
        return (output.stringValue, false)
    }
}
