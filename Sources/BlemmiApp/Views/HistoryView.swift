import SwiftUI
import BlemmiCore

@MainActor
struct HistoryView: View {
    @Bindable var appState: AppState

    private let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .short
        df.timeStyle = .short
        return df
    }()

    var body: some View {
        let stats = appState.stats
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Ledger")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Spacer()
                if !appState.history.isEmpty {
                    Button("Clear") {
                        appState.clearHistory()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                SummaryBox(label: "Sessions", value: "\(stats.totalSessions)")
                SummaryBox(label: "Focused", value: "\(stats.totalFocusedMinutes)m")
                SummaryBox(label: "Focus rate", value: "\(stats.averageFocusPercentage)%")
                SummaryBox(label: "Repelled", value: "\(stats.totalDistractionsRepelled)")
            }

            if appState.history.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    CharacterSpriteView(character: .blemmiWorking, size: 88)
                    Text("No sessions yet.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                List(appState.history) { record in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(record.task)
                                    .font(.system(size: 13, weight: .semibold))
                                if record.strictness == .vow {
                                    Text("VOW")
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(Color(red: 0.74, green: 0.20, blue: 0.14).opacity(0.16)))
                                        .foregroundStyle(Color(red: 0.74, green: 0.20, blue: 0.14))
                                }
                            }
                            Text(dateFormatter.string(from: record.startedAt))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(record.focusPercentage)% focused")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            Text("\(max(1, record.focusedSeconds / 60))m · \(record.distractionCount) scolds")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.inset)
            }
        }
        .padding(18)
    }
}

@MainActor
private struct SummaryBox: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
    }
}
