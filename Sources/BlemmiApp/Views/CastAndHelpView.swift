import SwiftUI
import BlemmiCore

@MainActor
struct CastAndHelpView: View {
    @Bindable var appState: AppState
    @State private var permissionMessage: String?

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
                        Text("The Cast")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text("Blemmi (8 chill & blocking poses), plus a cathedral gargoyle and medieval bestiary monsters.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(appState.isPreviewRunning ? "Stop preview" : "Preview scolding") {
                        appState.togglePreview()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.74, green: 0.20, blue: 0.14))
                    .disabled(appState.isSessionActive)
                }

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(CharacterID.galleryCast) { character in
                        VStack(spacing: 6) {
                            CharacterSpriteView(character: character, size: 84)
                            Text(character.displayName)
                                .font(.system(size: 12, weight: .semibold))
                                .multilineTextAlignment(.center)
                            Text(character.note)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 152)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
                    }
                }

                Divider()

                // Terse Help & Permissions
                VStack(alignment: .leading, spacing: 8) {
                    Text("Help")
                        .font(.system(size: 14, weight: .bold, design: .rounded))

                    HelpRow(key: "Blocking", value: "Allow only the apps and sites for one task. Anything else summons Blemmi and the bestiary.")
                    HelpRow(key: "Escalation", value: "1s: watching. 5s: candle-snuffer dims lights + admonishing Blemmi. 12s: multiplying + gargoyle. 22s: bestiary siege.")
                    HelpRow(key: "Poking", value: "Clicking a figure spawns another. Return to an allowed app to dismiss them.")
                    HelpRow(key: "Vow mode", value: "Blocks ending early or quitting until the timer finishes. (Option+Cmd+Q overrides in emergencies.)")
                    HelpRow(key: "Browsers", value: "Tab URL checks support Safari, Chrome, Arc, Brave, Edge, Vivaldi, and Orion.")
                    HelpRow(key: "Privacy", value: "100% local. No network calls, no cloud, no analytics. Tab URLs are checked in memory during sessions only and never saved.")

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
