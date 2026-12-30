import AppKit
import SwiftUI

@MainActor
final class BlemmiAppDelegate: NSObject, NSApplicationDelegate {
    weak var appState: AppState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let appState else { return .terminateNow }

        // In Strict (Vow) mode, refuse ordinary Cmd+Q until the timer expires.
        // Holding Option while quitting acts as an emergency escape hatch.
        if appState.isVowLocked && !NSEvent.modifierFlags.contains(.option) {
            appState.flashVowNotice()
            return .terminateCancel
        }

        appState.stopPreview()
        appState.overlayCoordinator.hideAll()
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState?.overlayCoordinator.hideAll()
    }
}

@main
@MainActor
struct BlemmiApp: App {
    @NSApplicationDelegateAdaptor(BlemmiAppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        Window("Blemmi", id: "main") {
            MainWindowView(appState: appState)
                .onAppear {
                    appDelegate.appState = appState
                }
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 560, height: 680)

        MenuBarExtra {
            MenuBarView(appState: appState)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: appState.escalation.tier >= .warning ? "exclamationmark.shield.fill" : "shield.lefthalf.filled")
                if appState.isSessionActive {
                    Text(appState.formattedRemainingTime)
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
