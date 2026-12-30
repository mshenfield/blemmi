import SwiftUI
import BlemmiCore

@MainActor
struct SessionSetupView: View {
    @Bindable var appState: AppState
    @State private var appSearch: String = ""
    @State private var domainInput: String = ""
    @State private var domainError: Bool = false

    private let presets: [(minutes: Int, label: String)] = [
        (15, "15m"),
        (60, "1h"),
        (120, "2h"),
        (240, "4h"),
        (480, "8h")
    ]
    private let quickDomains = ["github.com", "docs.google.com", "linear.app", "notion.so", "figma.com"]

    private var filteredApps: [DiscoveredApp] {
        let query = appSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return appState.discoveredApps }
        return appState.discoveredApps.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.bundleID.localizedCaseInsensitiveContains(query)
        }
    }

    private var hasSelectedBrowser: Bool {
        appState.selectedApps.contains { SupportedBrowser.isKnownBrowser(bundleID: $0.bundleID) }
    }

    private var draftHours: Int {
        appState.draftDurationMinutes / 60
    }

    private var draftRemainderMinutes: Int {
        appState.draftDurationMinutes % 60
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack(spacing: 14) {
                    CharacterSpriteView(character: .blemmiWorking, size: 68)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Blemmi")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                        Text("One task. Pick what you need. Everything else gets Blemmi'd.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                // 1. Task
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("1. Task")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField("Write intro, fix bug, read chapter...", text: $appState.draftTask)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 14))
                    }
                    .padding(4)
                }

                // 2. Duration & Mode
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("2. Duration")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            HStack(spacing: 10) {
                                HStack(spacing: 3) {
                                    Button("-") {
                                        appState.adjustDraftHours(by: -1)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .disabled(appState.draftDurationMinutes <= 5)

                                    Text("\(draftHours)h")
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                        .frame(minWidth: 22)

                                    Button("+") {
                                        appState.adjustDraftHours(by: 1)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .disabled(appState.draftDurationMinutes >= 480)
                                }

                                HStack(spacing: 3) {
                                    Button("-") {
                                        appState.adjustDraftMinutes(by: -5)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .disabled(appState.draftDurationMinutes <= 5)

                                    Text("\(draftRemainderMinutes)m")
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                        .frame(minWidth: 26)

                                    Button("+") {
                                        appState.adjustDraftMinutes(by: 5)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .disabled(appState.draftDurationMinutes >= 480)
                                }
                            }
                        }

                        // Quick presets up to 8 hours
                        HStack(spacing: 6) {
                            ForEach(presets, id: \.minutes) { preset in
                                Button(preset.label) {
                                    appState.setDraftDuration(minutes: preset.minutes)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(appState.draftDurationMinutes == preset.minutes ? Color(red: 0.74, green: 0.20, blue: 0.14) : nil)
                            }
                            Spacer()
                            Picker("", selection: $appState.strictness) {
                                ForEach(StrictnessMode.allCases) { mode in
                                    Text(mode.label).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 185)
                        }

                        HStack(spacing: 14) {
                            Toggle("Dim screen", isOn: $appState.dimScreenOnDistraction)
                            Toggle("Sounds", isOn: $appState.playSounds)
                            Spacer()
                            Text(appState.strictness.summary)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        .font(.system(size: 12))
                    }
                    .padding(4)
                }

                // 3. Allowed Apps
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("3. Allowed apps (\(appState.selectedApps.count))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Refresh") {
                                appState.refreshInstalledApps()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                        }

                        TextField("Filter apps...", text: $appSearch)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)

                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(filteredApps) { app in
                                    let selected = appState.isAppSelected(app.bundleID)
                                    Button {
                                        appState.toggleApp(app.asAllowedApp)
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(selected ? Color(red: 0.74, green: 0.20, blue: 0.14) : .secondary)
                                            Image(nsImage: app.icon)
                                                .resizable()
                                                .frame(width: 18, height: 18)
                                            Text(app.name)
                                                .font(.system(size: 13))
                                                .foregroundStyle(.primary)
                                            Spacer()
                                            if app.isRunning {
                                                Circle()
                                                    .fill(.green)
                                                    .frame(width: 6, height: 6)
                                                    .help("Running")
                                            }
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(selected ? Color.primary.opacity(0.06) : Color.clear)
                                        )
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .frame(height: 150)
                    }
                    .padding(4)
                }

                // 4. Allowed Sites (for Safari / Chrome / Arc / Brave / Edge / Orion)
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("4. Allowed sites (optional)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Toggle("Any site in allowed browsers", isOn: $appState.allowAllSitesInAllowedBrowsers)
                                .font(.system(size: 11))
                                .toggleStyle(.checkbox)
                        }

                        if !appState.allowAllSitesInAllowedBrowsers {
                            HStack(spacing: 6) {
                                TextField("domain.com (e.g. docs.google.com)", text: $domainInput)
                                    .textFieldStyle(.roundedBorder)
                                    .controlSize(.small)
                                    .onSubmit { submitDomain() }
                                Button("Add") { submitDomain() }
                                    .controlSize(.small)
                            }

                            if domainError {
                                Text("Enter a valid domain like github.com")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.red)
                            }

                            if !appState.allowedDomains.isEmpty {
                                FlowTagsView(items: appState.allowedDomains) { domain in
                                    HStack(spacing: 4) {
                                        Text(domain)
                                            .font(.system(size: 11, weight: .medium))
                                        Button {
                                            appState.removeDomain(domain)
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9, weight: .bold))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                                }
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        Text("Quick add:")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                        ForEach(quickDomains, id: \.self) { dom in
                                            Button(dom) {
                                                appState.addDomain(dom)
                                            }
                                            .buttonStyle(.plain)
                                            .font(.system(size: 11))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().stroke(Color.secondary.opacity(0.35)))
                                        }
                                    }
                                }
                            }

                            if hasSelectedBrowser && appState.allowedDomains.isEmpty {
                                Text("No sites listed: selected browsers can open any tab.")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(4)
                }

                // Actions
                HStack(spacing: 10) {
                    Button {
                        appState.startSession()
                    } label: {
                        Text("Start focus")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.74, green: 0.20, blue: 0.14))
                    .keyboardShortcut(.return, modifiers: .command)

                    Button(appState.isPreviewRunning ? "Stop preview" : "Preview") {
                        appState.togglePreview()
                    }
                    .buttonStyle(.bordered)
                    .help("Preview a Blemmi scenario and exit animation on your desktop.")
                }
            }
            .padding(18)
        }
    }

    private func submitDomain() {
        let trimmed = domainInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if appState.addDomain(trimmed) {
            domainInput = ""
            domainError = false
        } else {
            domainError = true
        }
    }
}

/// Simple wrapping tag layout for domain chips.
@MainActor
struct FlowTagsView<Item: Hashable, Content: View>: View {
    let items: [Item]
    @ViewBuilder let content: @MainActor (Item) -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items, id: \.self) { item in
                    content(item)
                }
            }
        }
    }
}
