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
        (30, "30m"),
        (60, "1h"),
        (120, "2h"),
        (240, "4h")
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
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center, spacing: 14) {
                            DurationDialView(minutes: $appState.draftDurationMinutes)

                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("2. Duration")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(AppState.formatDuration(minutes: appState.draftDurationMinutes))
                                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                                }

                                // Quick-rising presets up to 4 hours
                                HStack(spacing: 6) {
                                    ForEach(presets, id: \.minutes) { preset in
                                        Button(preset.label) {
                                            appState.setDraftDuration(minutes: preset.minutes)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .tint(appState.draftDurationMinutes == preset.minutes ? Color(red: 0.74, green: 0.20, blue: 0.14) : nil)
                                    }
                                }

                                // Hour & minute step controls
                                HStack(spacing: 12) {
                                    HStack(spacing: 4) {
                                        Text("\(draftHours)h")
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                            .frame(width: 24, alignment: .trailing)
                                        Button("-") {
                                            appState.adjustDraftHours(by: -1)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .disabled(appState.draftDurationMinutes <= 5)
                                        Button("+1h") {
                                            appState.adjustDraftHours(by: 1)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .disabled(appState.draftDurationMinutes >= 240)
                                    }

                                    HStack(spacing: 4) {
                                        Text("\(draftRemainderMinutes)m")
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                            .frame(width: 30, alignment: .trailing)
                                        Button("-5m") {
                                            appState.adjustDraftMinutes(by: -5)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .disabled(appState.draftDurationMinutes <= 5)
                                        Button("+5m") {
                                            appState.adjustDraftMinutes(by: 5)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .disabled(appState.draftDurationMinutes >= 240)
                                    }
                                }
                            }
                        }

                        Divider()

                        HStack(spacing: 12) {
                            Picker("", selection: $appState.strictness) {
                                ForEach(StrictnessMode.allCases) { mode in
                                    Text(mode.label).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 190)

                            Spacer()

                            Toggle("Dim", isOn: $appState.dimScreenOnDistraction)
                            Toggle("Sound", isOn: $appState.playSounds)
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
                        .frame(height: 145)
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

/// Interactive circular 4-hour duration dial supporting drag & click in 15m / 1h increments.
@MainActor
struct DurationDialView: View {
    @Binding var minutes: Int

    private let maxMinutes: Double = 240.0
    private let dialSize: CGFloat = 78

    private var progress: Double {
        min(1.0, max(0.0, Double(minutes) / maxMinutes))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 7)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    Color(red: 0.74, green: 0.20, blue: 0.14),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            // 1h, 2h, 3h, 4h quarter markers around the dial
            ForEach(0..<4, id: \.self) { quarter in
                Circle()
                    .fill(Color.secondary.opacity(0.55))
                    .frame(width: 3, height: 3)
                    .offset(y: -(dialSize / 2.0))
                    .rotationEffect(.degrees(Double(quarter) * 90.0))
            }

            VStack(spacing: 1) {
                Text(AppState.formatDuration(minutes: minutes))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Text("max 4h")
                    .font(.system(size: 8))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: dialSize, height: dialSize)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    updateMinutes(for: value.location)
                }
        )
        .help("Drag around dial (up to 4 hours; snaps to 15m and hour ticks).")
    }

    private func updateMinutes(for point: CGPoint) {
        let center = CGPoint(x: dialSize / 2.0, y: dialSize / 2.0)
        let dx = Double(point.x - center.x)
        let dy = Double(point.y - center.y)
        var angle = atan2(dy, dx) + (.pi / 2.0)
        if angle < 0 { angle += 2.0 * .pi }
        let fraction = angle / (2.0 * .pi)
        let rawMinutes = fraction * maxMinutes
        // Snap to 15-minute increments (and cleanly hits 1h, 2h, 3h, 4h ticks)
        let snapped = max(15, min(240, Int((rawMinutes / 15.0).rounded()) * 15))
        minutes = snapped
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
