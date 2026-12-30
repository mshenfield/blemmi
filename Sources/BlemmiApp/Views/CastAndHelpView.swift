import SwiftUI
import BlemmiCore

@MainActor
struct CastAndHelpView: View {
    @Bindable var appState: AppState
    @State private var permissionMessage: String?
    @State private var previewExit: ExitChoreography = .cartwheelOff

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blemmi & Animations")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text("Slow, pixel-locked Blemmi animations, flickering candles, and a carrier Angel.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if appState.isPreviewRunning {
                        Button("Stop preview") {
                            appState.stopPreview()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.74, green: 0.20, blue: 0.14))
                    }
                }

                // Quick scenario & exit testers
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Test scenarios on your desktop")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 6) {
                            ForEach(BlockingScenario.allCases) { scenario in
                                Button(scenario.label) {
                                    appState.startPreview(scenario: scenario, exit: previewExit)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(appState.isSessionActive)
                                .help(scenario.summary)
                            }
                        }

                        HStack(spacing: 8) {
                            Text("Exit:")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Picker("", selection: $previewExit) {
                                ForEach(ExitChoreography.allCases) { exit in
                                    Text(exit.label).tag(exit)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .padding(4)
                }

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(CharacterID.galleryCast) { character in
                        VStack(spacing: 6) {
                            CharacterSpriteView(character: character, size: 80)
                            Text(character.displayName)
                                .font(.system(size: 11, weight: .semibold))
                                .multilineTextAlignment(.center)
                            Text(character.note)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 146)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
                    }
                }

                Divider()

                // Terse Help & Permissions
                VStack(alignment: .leading, spacing: 8) {
                    Text("Help")
                        .font(.system(size: 14, weight: .bold, design: .rounded))

                    HelpRow(key: "Idle", value: "Slowly reads & settles pages, swings its club, or sips its warm cup—switching randomly roughly every 7 minutes.")
                    HelpRow(key: "Blocking", value: "Stands up taller and triggers rotating tactics: Candlelight (palm orb expands into glowing candles), Growing Stack (Blemmis march & jump until screen is covered), or Blemmi March (Angels drop Blemmis who march along the bottom).")
                    HelpRow(key: "Exits", value: "Returning to work randomly dismisses Blemmis via smooth Cartwheel off-screen or Angel carry-away.")
                    HelpRow(key: "Poking", value: "Clicking corner Blemmi while distracted marches another Blemmi in from the screen edge.")
                    HelpRow(key: "Vow mode", value: "Blocks ending early or quitting until the timer finishes. (Option+Cmd+Q overrides in emergencies.)")
                    HelpRow(key: "Modes", value: "Defaults to blocking specific websites (all apps allowed). Optional toggle below switches to traditional allowed-apps mode; macOS system apps are always allowed.")
                    HelpRow(key: "Browsers", value: "Tab URL checks support Safari, Chrome, Arc, Brave, Edge, Vivaldi, and Orion.")
                    HelpRow(key: "Privacy", value: "100% local. No network calls, no cloud, no analytics. Tab URLs are checked in memory only and never saved.")

                    Toggle("Save session ledger locally", isOn: $appState.saveSessionHistory)
                        .font(.system(size: 11))
                        .padding(.top, 2)
                        .onChange(of: appState.saveSessionHistory) { _, _ in
                            appState.saveDraftPreferences()
                        }

                    HStack(spacing: 10) {
                        Button("Check browser permission") {
                            appState.checkBrowserPermission()
                            permissionMessage = appState.automationPermissionWarning
                                ? "Denied. Enable Blemmi under System Settings > Privacy & Security > Automation."
                                : "Browser Automation ready."
                        }
                        .controlSize(.small)

                        if let permissionMessage {
                            Text(permissionMessage)
                                .font(.system(size: 11))
                                .foregroundStyle(appState.automationPermissionWarning ? .red : .secondary)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(18)
        }
    }
}

@MainActor
private struct HelpRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(key)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 72, alignment: .leading)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11))
                .foregroundStyle(.primary)
        }
    }
}
