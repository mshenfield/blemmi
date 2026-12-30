import SwiftUI

enum MainTab: String, CaseIterable, Identifiable, Sendable {
    case focus = "Focus"
    case ledger = "Ledger"
    case cast = "Cast & Help"

    var id: String { rawValue }
}

@MainActor
struct MainWindowView: View {
    @Bindable var appState: AppState
    @State private var selectedTab: MainTab = .focus

    var body: some View {
        VStack(spacing: 0) {
            // Compact top tab strip
            HStack {
                Picker("", selection: $selectedTab) {
                    ForEach(MainTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 290)
                Spacer()
                if appState.isSessionActive {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(appState.escalation.tier >= .warning ? Color.red : Color.green)
                            .frame(width: 7, height: 7)
                        Text(appState.formattedRemainingTime)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.03))

            Divider()

            Group {
                switch selectedTab {
                case .focus:
                    if appState.isSessionActive {
                        ActiveSessionView(appState: appState)
                    } else {
                        SessionSetupView(appState: appState)
                    }
                case .ledger:
                    HistoryView(appState: appState)
                case .cast:
                    CastAndHelpView(appState: appState)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 520, idealWidth: 560, minHeight: 620, idealHeight: 680)
    }
}
