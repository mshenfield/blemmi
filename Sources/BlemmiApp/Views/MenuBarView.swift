import AppKit
import SwiftUI
import BlemmiCore

@MainActor
struct MenuBarView: View {
    @Bindable var appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if appState.isSessionActive {
                HStack(spacing: 10) {
                    CharacterSpriteView(character: appState.escalation.cornerCharacter, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.formattedRemainingTime)
                            .font(.system(size: 18, weight: .bold, design: .monospaced))
                        Text(appState.activeConfig?.task ?? "Focus")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                }

                if let msg = appState.vowNotice ?? appState.escalation.cornerMessage {
                    Text(msg)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color(red: 0.74, green: 0.18, blue: 0.14))
                }

                Divider()

                if appState.activeConfig?.blockingMode == .allowApps {
                    Button("Back to allowed app") {
                        appState.returnToAllowedApp()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.74, green: 0.20, blue: 0.14))
                    .frame(maxWidth: .infinity)
                }

                HStack {
                    Button("Open Blemmi") {
                        openMainWindow()
                    }
                    Spacer()
                    Button(appState.isVowLocked ? "Locked" : "End") {
                        _ = appState.endSession()
                    }
                }
            } else {
                HStack(spacing: 10) {
                    CharacterSpriteView(character: .blemmiRead1, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blemmi")
                            .font(.system(size: 13, weight: .bold))
                        Text("Idle.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Divider()

                Button("Open Blemmi") {
                    openMainWindow()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.74, green: 0.20, blue: 0.14))
                .frame(maxWidth: .infinity)

                Button(appState.isPreviewRunning ? "Stop preview" : "Preview scolding") {
                    appState.togglePreview()
                }
                .frame(maxWidth: .infinity)

                Divider()

                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
        .padding(12)
        .frame(width: 240)
    }

    private func openMainWindow() {
        openWindow(id: "main")
        NSApp.activate()
    }
}
