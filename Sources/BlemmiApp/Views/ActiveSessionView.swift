import SwiftUI
import BlemmiCore

@MainActor
struct ActiveSessionView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 6)

            CharacterSpriteView(
                character: appState.escalation.cornerCharacter,
                size: 130,
                clipFrame: appState.escalation.cornerClipFrame
            )
            .onTapGesture {
                appState.clickCompanion()
            }

            VStack(spacing: 4) {
                Text(appState.formattedRemainingTime)
                    .font(.system(size: 46, weight: .bold, design: .monospaced))
                    .contentTransition(.numericText())

                Text(appState.activeConfig?.task ?? "Focus")
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                if let msg = appState.vowNotice ?? appState.escalation.cornerMessage {
                    Text(msg)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(appState.escalation.tier >= .warning || appState.vowNotice != nil ? Color(red: 0.74, green: 0.18, blue: 0.14) : .secondary)
                        .padding(.top, 2)
                }
            }

            // Live stats row
            HStack(spacing: 24) {
                StatCell(title: "Focus", value: "\(appState.liveFocusPercentage)%")
                StatCell(title: "Distractions", value: "\(appState.escalation.totalDistractionEpisodes)")
                StatCell(title: "Mode", value: appState.activeConfig?.strictness.label ?? "Normal")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

            // Active rules summary
            if let config = appState.activeConfig {
                VStack(alignment: .leading, spacing: 4) {
                    if config.blockingMode == .blockSites {
                        Text("All apps allowed")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Allowed apps: \(config.allowedApps.map(\.name).joined(separator: ", "))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    if !config.blockedDomains.isEmpty {
                        Text("Blocked sites: \(config.blockedDomains.joined(separator: ", "))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } else if config.blockingMode == .blockSites {
                        Text("No sites blocked")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: 420)
            }

            if appState.automationPermissionWarning {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Browser tab checks blocked. Enable Automation for Blemmi in System Settings.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
            }

            // Controls
            HStack(spacing: 12) {
                if appState.activeConfig?.blockingMode == .allowApps {
                    Button("Back to allowed app") {
                        appState.returnToAllowedApp()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.74, green: 0.20, blue: 0.14))
                }

                if appState.activeConfig?.strictness == .normal,
                   case .distracted(let reason) = appState.lastEvaluation {
                    switch reason {
                    case .disallowedApp:
                        Button("Allow current app") {
                            appState.allowCurrentAppMidSession()
                        }
                        .buttonStyle(.bordered)
                    case .disallowedSite(_, let domain):
                        Button("Unblock \(domain)") {
                            appState.unblockDomainMidSession(domain)
                        }
                        .buttonStyle(.bordered)
                    case .unknownSiteInBrowser:
                        EmptyView()
                    }
                }

                Button(appState.isVowLocked ? "Locked (Vow)" : "End session") {
                    _ = appState.endSession()
                }
                .buttonStyle(.bordered)
            }

            Spacer(minLength: 10)
        }
        .padding(20)
    }
}

@MainActor
private struct StatCell: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}
