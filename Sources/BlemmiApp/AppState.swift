import AppKit
import Foundation
import Observation
import BlemmiCore

/// Central observable state coordinating focus sessions, workspace monitoring, choreography, and overlays.
@Observable
@MainActor
final class AppState {
    // MARK: - Draft Configuration (persisted lightly via UserDefaults)
    var draftTask: String = ""
    var draftDurationMinutes: Int = 30
    var blockedDomains: [String] = []
    var restrictToAllowedApps: Bool = false
    var selectedApps: [AllowedApp] = []
    var allowedDomains: [String] = []
    var allowAllSitesInAllowedBrowsers: Bool = false
    var strictness: StrictnessMode = .normal
    var playSounds: Bool = true
    var dimScreenOnDistraction: Bool = true
    var saveSessionHistory: Bool = true
    var appSortOrder: AppSortOrder = .recentlyUsed
    var enabledScenarios: [BlockingScenario] = BlockingScenario.allCases
    var enabledExits: [ExitChoreography] = ExitChoreography.allCases

    // MARK: - Discovered System Apps
    var discoveredApps: [DiscoveredApp] = []
    var recentlyUsedAppDates: [String: Date] = [:]

    // MARK: - Active Session State
    var isSessionActive: Bool = false
    var activeConfig: SessionConfig?
    var sessionStartedAt: Date?
    var remainingSeconds: Int = 0
    var focusedSeconds: Int = 0
    var distractedSeconds: Int = 0
    var lastEvaluation: EvaluationResult = .allowed
    var lastActiveApp: AllowedApp?
    var vowNotice: String?

    // MARK: - Escalation & Preview State
    var escalation = EscalationEngine()
    var isPreviewRunning: Bool = false
    var previewLabel: String = "Preview"
    private var previewCycleIndex: Int = 0

    // MARK: - History & Permissions
    var history: [SessionRecord] = []
    var automationPermissionWarning: Bool = false

    // MARK: - Collaborators
    private let evaluator = DistractionEvaluator()
    private let monitor = WorkspaceMonitor()
    private let historyStore: SessionHistoryStore
    let overlayCoordinator = OverlayCoordinator()
    private var tickTask: Task<Void, Never>?
    private var animationTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var vowNoticeClearTask: Task<Void, Never>?

    init(historyStore: SessionHistoryStore = SessionHistoryStore()) {
        self.historyStore = historyStore
        self.history = historyStore.load()
        self.discoveredApps = InstalledAppsProvider.discoverApps()
        restoreDraftPreferences()
    }

    var stats: FocusStats {
        FocusStats(records: history)
    }

    var isVowLocked: Bool {
        isSessionActive && (activeConfig?.strictness == .vow) && remainingSeconds > 0
    }

    var formattedRemainingTime: String {
        Self.formatClock(seconds: remainingSeconds)
    }

    var liveFocusPercentage: Int {
        let total = focusedSeconds + distractedSeconds
        guard total > 0 else { return 100 }
        return Int((Double(focusedSeconds) / Double(total) * 100.0).rounded())
    }

    static func formatClock(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let hours = clamped / 3600
        let mins = (clamped % 3600) / 60
        let secs = clamped % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }

    static func formatDuration(minutes: Int) -> String {
        let clamped = max(1, min(480, minutes))
        let h = clamped / 60
        let m = clamped % 60
        if h > 0 && m > 0 {
            return "\(h)h \(m)m"
        } else if h > 0 {
            return "\(h)h"
        } else {
            return "\(m)m"
        }
    }

    // MARK: - Draft Helpers

    func setDraftDuration(minutes: Int) {
        draftDurationMinutes = max(5, min(480, minutes))
    }

    func adjustDraftHours(by delta: Int) {
        let next = draftDurationMinutes + delta * 60
        if next < 5 {
            draftDurationMinutes = 5
        } else if next > 480 {
            draftDurationMinutes = 480
        } else {
            draftDurationMinutes = next
        }
    }

    func adjustDraftMinutes(by delta: Int) {
        let next = draftDurationMinutes + delta
        draftDurationMinutes = max(5, min(480, next))
    }

    func refreshInstalledApps() {
        discoveredApps = InstalledAppsProvider.discoverApps()
    }

    func sortedDiscoveredApps(matching query: String) -> [DiscoveredApp] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = trimmed.isEmpty ? discoveredApps : discoveredApps.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed) ||
            $0.bundleID.localizedCaseInsensitiveContains(trimmed)
        }

        switch appSortOrder {
        case .alphabetical:
            return matching.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .recentlyUsed:
            return matching.sorted { lhs, rhs in
                let lhsDate = max(lhs.lastUsedDate, recentlyUsedAppDates[lhs.bundleID] ?? .distantPast)
                let rhsDate = max(rhs.lastUsedDate, recentlyUsedAppDates[rhs.bundleID] ?? .distantPast)
                if lhsDate != rhsDate {
                    return lhsDate > rhsDate
                }
                if lhs.isRunning != rhs.isRunning {
                    return lhs.isRunning
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    func toggleApp(_ app: AllowedApp) {
        if let idx = selectedApps.firstIndex(where: { $0.bundleID == app.bundleID }) {
            selectedApps.remove(at: idx)
        } else {
            selectedApps.append(app)
            recentlyUsedAppDates[app.bundleID] = Date()
        }
        saveDraftPreferences()
    }

    func isAppSelected(_ bundleID: String) -> Bool {
        selectedApps.contains { $0.bundleID == bundleID }
    }

    @discardableResult
    func addBlockedDomain(_ raw: String) -> Bool {
        guard let normalized = DistractionEvaluator.normalizeDomain(raw) else {
            return false
        }
        if !blockedDomains.contains(normalized) {
            blockedDomains.append(normalized)
            saveDraftPreferences()
        }
        return true
    }

    func removeBlockedDomain(_ domain: String) {
        blockedDomains.removeAll { $0 == domain }
        saveDraftPreferences()
    }

    @discardableResult
    func addDomain(_ raw: String) -> Bool {
        guard let normalized = DistractionEvaluator.normalizeDomain(raw) else {
            return false
        }
        if !allowedDomains.contains(normalized) {
            allowedDomains.append(normalized)
            saveDraftPreferences()
        }
        return true
    }

    func removeDomain(_ domain: String) {
        allowedDomains.removeAll { $0 == domain }
        saveDraftPreferences()
    }

    func isScenarioEnabled(_ scenario: BlockingScenario) -> Bool {
        enabledScenarios.contains(scenario)
    }

    func toggleScenario(_ scenario: BlockingScenario) {
        if let idx = enabledScenarios.firstIndex(of: scenario) {
            enabledScenarios.remove(at: idx)
        } else {
            enabledScenarios.append(scenario)
            enabledScenarios.sort {
                (BlockingScenario.allCases.firstIndex(of: $0) ?? 0) < (BlockingScenario.allCases.firstIndex(of: $1) ?? 0)
            }
        }
        escalation.enabledScenarios = enabledScenarios
        if var config = activeConfig {
            config.enabledScenarios = enabledScenarios
            activeConfig = config
        }
        saveDraftPreferences()
    }

    func isExitEnabled(_ exit: ExitChoreography) -> Bool {
        enabledExits.contains(exit)
    }

    func toggleExit(_ exit: ExitChoreography) {
        if let idx = enabledExits.firstIndex(of: exit) {
            enabledExits.remove(at: idx)
        } else {
            enabledExits.append(exit)
            enabledExits.sort {
                (ExitChoreography.allCases.firstIndex(of: $0) ?? 0) < (ExitChoreography.allCases.firstIndex(of: $1) ?? 0)
            }
        }
        escalation.enabledExits = enabledExits
        if var config = activeConfig {
            config.enabledExits = enabledExits
            activeConfig = config
        }
        saveDraftPreferences()
    }

    // MARK: - Session Lifecycle

    func startSession() {
        stopPreview()
        let cleanedTask = draftTask.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTask = cleanedTask.isEmpty ? "Focus" : cleanedTask

        let mode: BlockingMode = restrictToAllowedApps ? .allowApps : .blockSites
        var apps: [AllowedApp] = []
        if mode == .allowApps {
            // Default to currently selected apps; if none chosen, allow the first running non-system app so user isn't stuck.
            apps = selectedApps
            if apps.isEmpty, let fallback = discoveredApps.first(where: { $0.isRunning }) {
                apps = [fallback.asAllowedApp]
            }
        }

        let config = SessionConfig(
            task: finalTask,
            durationSeconds: max(1, draftDurationMinutes) * 60,
            blockingMode: mode,
            blockedDomains: blockedDomains,
            allowedApps: apps,
            allowedDomains: allowedDomains,
            allowAllSitesInAllowedBrowsers: allowAllSitesInAllowedBrowsers,
            strictness: strictness,
            playSounds: playSounds,
            dimScreenOnDistraction: dimScreenOnDistraction,
            enabledScenarios: enabledScenarios,
            enabledExits: enabledExits
        )

        saveDraftPreferences()
        activeConfig = config
        sessionStartedAt = Date()
        remainingSeconds = config.durationSeconds
        focusedSeconds = 0
        distractedSeconds = 0
        lastEvaluation = .allowed
        escalation = EscalationEngine()
        escalation.enabledScenarios = enabledScenarios
        escalation.enabledExits = enabledExits
        isSessionActive = true
        vowNotice = nil

        monitor.startObservingAppSwitches { [weak self] in
            self?.evaluateImmediatelyWithoutAdvancingClock()
        }

        overlayCoordinator.bind(appState: self)
        overlayCoordinator.showCompanion()
        overlayCoordinator.syncOverlays(from: self)

        startTickTimer()
        startAnimationLoop()
        if mode == .allowApps {
            _ = monitor.activatePreferredAllowedApp(from: config.allowedApps)
        }
    }

    /// Attempts to end the session early. Blocked in Strict (Vow) mode unless `force` is true (timer expired).
    @discardableResult
    func endSession(force: Bool = false) -> Bool {
        guard isSessionActive else { return true }
        if !force && isVowLocked {
            flashVowNotice()
            return false
        }

        let completedFull = remainingSeconds <= 0
        if saveSessionHistory, let config = activeConfig, let started = sessionStartedAt {
            let record = SessionRecord(
                task: config.task,
                startedAt: started,
                endedAt: Date(),
                plannedSeconds: config.durationSeconds,
                focusedSeconds: focusedSeconds,
                distractedSeconds: distractedSeconds,
                distractionCount: escalation.totalDistractionEpisodes,
                completedFullDuration: completedFull,
                strictness: config.strictness
            )
            if let updated = try? historyStore.append(record) {
                history = updated
            }
        }

        if completedFull {
            SoundEffects.playComplete(enabled: activeConfig?.playSounds ?? playSounds)
        }

        teardownSession()
        return true
    }

    /// Adds the currently active app to the live session (only allowed in Normal mode).
    func allowCurrentAppMidSession() {
        guard isSessionActive, var config = activeConfig, config.strictness == .normal else {
            flashVowNotice()
            return
        }
        guard let app = lastActiveApp else { return }
        if !config.allowedApps.contains(app) {
            config.allowedApps.append(app)
            activeConfig = config
            evaluateImmediatelyWithoutAdvancingClock()
        }
    }

    /// Removes a blocked domain from the live session (only allowed in Normal mode).
    func unblockDomainMidSession(_ domain: String) {
        guard isSessionActive, var config = activeConfig, config.strictness == .normal else {
            flashVowNotice()
            return
        }
        config.blockedDomains.removeAll { DistractionEvaluator.host(domain, matchesDomain: $0) }
        activeConfig = config
        evaluateImmediatelyWithoutAdvancingClock()
    }

    /// Brings the user back to an allowed application immediately.
    func returnToAllowedApp() {
        if isPreviewRunning {
            stopPreview()
            return
        }
        guard let config = activeConfig else { return }
        _ = monitor.activatePreferredAllowedApp(from: config.allowedApps)
    }

    /// Called when the user clicks corner Blemmi (calm OR distracted) to play a seamless 16 fps click reaction.
    func clickCompanion() {
        let shouldSound = activeConfig?.playSounds ?? playSounds
        _ = escalation.handleCornerClick()
        SoundEffects.playPoke(enabled: shouldSound)
        overlayCoordinator.syncOverlays(from: self)
    }

    /// Previews a specific click reaction on the corner companion through the Hub-Pose Transition Graph.
    func previewClickReaction(_ reaction: ClickReactionKind) {
        if isSessionActive {
            escalation.triggerClickReaction(reaction)
            SoundEffects.playPoke(enabled: activeConfig?.playSounds ?? playSounds)
            overlayCoordinator.syncOverlays(from: self)
            return
        }
        stopPreview()
        isPreviewRunning = true
        previewLabel = reaction.label
        escalation = EscalationEngine()
        escalation.triggerClickReaction(reaction)

        overlayCoordinator.bind(appState: self)
        overlayCoordinator.showCompanion()
        SoundEffects.playPoke(enabled: playSounds)
        overlayCoordinator.syncOverlays(from: self)

        previewTask = Task { @MainActor [weak self] in
            var frames = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard !Task.isCancelled, let self, self.isPreviewRunning else { break }
                frames += 1
                self.escalation.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                self.overlayCoordinator.syncOverlays(from: self)
                if frames >= 120 && !self.escalation.poseGraph.isTransitioningOrReacting {
                    self.stopPreview()
                    break
                }
            }
        }
    }

    /// Called when the user clicks while distracted (preserved for compatibility).
    func pokeFigure() {
        clickCompanion()
    }

    /// Toggles a desktop choreography preview (rotates configured scenarios & exits if none specified).
    func togglePreview() {
        if isPreviewRunning {
            stopPreview()
            return
        }
        let scenarios = enabledScenarios.isEmpty ? BlockingScenario.allCases : enabledScenarios
        let exits = enabledExits.isEmpty ? ExitChoreography.allCases : enabledExits
        let scenario = scenarios[previewCycleIndex % scenarios.count]
        let exit = exits[previewCycleIndex % exits.count]
        previewCycleIndex += 1
        startPreview(scenario: scenario, exit: exit)
    }

    /// Plays a specific Blemmi blocking scenario followed by a chosen dismissal exit on the desktop.
    func startPreview(scenario: BlockingScenario, exit: ExitChoreography? = nil) {
        guard !isSessionActive else { return }
        stopPreview()

        let exitPool = enabledExits.isEmpty ? ExitChoreography.allCases : enabledExits
        let chosenExit = exit ?? exitPool[previewCycleIndex % exitPool.count]
        isPreviewRunning = true
        previewLabel = "\(scenario.label) → \(chosenExit.label)"

        escalation = EscalationEngine()
        escalation.enabledScenarios = enabledScenarios
        escalation.enabledExits = enabledExits
        escalation.preferredScenario = scenario
        escalation.preferredExit = chosenExit

        overlayCoordinator.bind(appState: self)
        overlayCoordinator.showCompanion()

        let sampleReason = DistractionReason.disallowedSite(appName: "Browser", domain: "distraction.example")
        // Advance quickly to admonition tier so the chosen scenario starts right away
        for _ in 0..<4 {
            _ = escalation.tick(evaluation: .distracted(reason: sampleReason))
        }
        SoundEffects.play(for: escalation.tier, enabled: playSounds)
        overlayCoordinator.syncOverlays(from: self)

        previewTask = Task { @MainActor [weak self] in
            var frames = 0
            let scenarioFrames = 420 // ~14 seconds of smooth 30 fps choreography
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard !Task.isCancelled, let self, self.isPreviewRunning else { break }
                frames += 1

                if frames == scenarioFrames {
                    // Return to task -> triggers dismissal choreography
                    _ = self.escalation.tick(evaluation: .allowed)
                } else if frames < scenarioFrames {
                    if frames % 30 == 0 {
                        let cue = self.escalation.tick(evaluation: .distracted(reason: sampleReason))
                        if cue {
                            SoundEffects.play(for: self.escalation.tier, enabled: self.playSounds)
                        }
                    }
                    self.escalation.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                } else {
                    self.escalation.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                    if !self.escalation.isExiting && frames >= scenarioFrames + 84 {
                        self.stopPreview()
                        break
                    }
                }
                self.overlayCoordinator.syncOverlays(from: self)
            }
        }
    }

    func stopPreview() {
        previewTask?.cancel()
        previewTask = nil
        if isPreviewRunning {
            isPreviewRunning = false
            previewLabel = "Preview"
            escalation.reset()
            overlayCoordinator.hideAll()
        }
    }

    func checkBrowserPermission() {
        let ok = monitor.probeBrowserAutomationPermission()
        automationPermissionWarning = !ok
    }

    func clearHistory() {
        try? historyStore.clear()
        history = []
    }

    func flashVowNotice() {
        vowNotice = AdmonitionLines.pick(from: AdmonitionLines.vowLockedLines, seed: remainingSeconds + focusedSeconds)
        SoundEffects.play(for: .warning, enabled: activeConfig?.playSounds ?? playSounds)
        vowNoticeClearTask?.cancel()
        vowNoticeClearTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(3))
            self?.vowNotice = nil
        }
    }

    // MARK: - Private Monitoring & 30fps Smooth Animation Loops

    private func startTickTimer() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                self.handleSecondTick()
            }
        }
    }

    private func startAnimationLoop() {
        animationTask?.cancel()
        animationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard !Task.isCancelled, let self, self.isSessionActive else { break }
                self.escalation.stepAnimation(dt: EscalationEngine.smoothStepSeconds)
                self.overlayCoordinator.syncOverlays(from: self)
            }
        }
    }

    private func handleSecondTick() {
        guard isSessionActive, let config = activeConfig else { return }

        remainingSeconds = max(0, remainingSeconds - 1)
        if remainingSeconds == 0 {
            _ = endSession(force: true)
            return
        }

        let needsBrowserURL = config.needsBrowserURLInspection
        if let context = monitor.captureActiveContext(shouldInspectBrowserURL: needsBrowserURL) {
            lastActiveApp = AllowedApp(bundleID: context.bundleID, name: context.appName)
            recentlyUsedAppDates[context.bundleID] = Date()
            automationPermissionWarning = monitor.lastKnownAutomationDenied
            let evaluation = evaluator.evaluate(context: context, config: config)
            lastEvaluation = evaluation

            if evaluation.isDistracted {
                distractedSeconds += 1
            } else {
                focusedSeconds += 1
            }

            let shouldCue = escalation.tick(evaluation: evaluation)
            if shouldCue {
                SoundEffects.play(for: escalation.tier, enabled: config.playSounds)
            }
            overlayCoordinator.syncOverlays(from: self)
        }
    }

    private func evaluateImmediatelyWithoutAdvancingClock() {
        guard isSessionActive, let config = activeConfig else { return }
        let needsBrowserURL = config.needsBrowserURLInspection
        if let context = monitor.captureActiveContext(shouldInspectBrowserURL: needsBrowserURL) {
            lastActiveApp = AllowedApp(bundleID: context.bundleID, name: context.appName)
            recentlyUsedAppDates[context.bundleID] = Date()
            let evaluation = evaluator.evaluate(context: context, config: config)
            lastEvaluation = evaluation
            if !evaluation.isDistracted && escalation.tier != .calm {
                escalation.tick(evaluation: .allowed)
                overlayCoordinator.syncOverlays(from: self)
            }
        }
    }

    private func teardownSession() {
        tickTask?.cancel()
        tickTask = nil
        animationTask?.cancel()
        animationTask = nil
        monitor.stopObservingAppSwitches()
        isSessionActive = false
        activeConfig = nil
        sessionStartedAt = nil
        lastActiveApp = nil
        lastEvaluation = .allowed
        escalation.reset()
        overlayCoordinator.hideAll()
    }

    // MARK: - Lightweight Local-Only Draft Persistence

    func saveDraftPreferences() {
        let ud = UserDefaults.standard
        ud.set(draftDurationMinutes, forKey: "blemmi.draftDurationMinutes")
        ud.set(blockedDomains, forKey: "blemmi.blockedDomains")
        ud.set(restrictToAllowedApps, forKey: "blemmi.restrictToAllowedApps")
        ud.set(appSortOrder.rawValue, forKey: "blemmi.appSortOrder")
        ud.set(enabledScenarios.map(\.rawValue), forKey: "blemmi.enabledScenarios")
        ud.set(enabledExits.map(\.rawValue), forKey: "blemmi.enabledExits")
        ud.set(allowedDomains, forKey: "blemmi.allowedDomains")
        ud.set(allowAllSitesInAllowedBrowsers, forKey: "blemmi.allowAllSites")
        ud.set(strictness.rawValue, forKey: "blemmi.strictness")
        ud.set(playSounds, forKey: "blemmi.playSounds")
        ud.set(dimScreenOnDistraction, forKey: "blemmi.dimScreen")
        ud.set(saveSessionHistory, forKey: "blemmi.saveSessionHistory")
        if let encodedApps = try? JSONEncoder().encode(selectedApps) {
            ud.set(encodedApps, forKey: "blemmi.selectedApps")
        }
    }

    private func restoreDraftPreferences() {
        let ud = UserDefaults.standard
        let savedDuration = ud.integer(forKey: "blemmi.draftDurationMinutes")
        if savedDuration >= 5 {
            draftDurationMinutes = min(480, savedDuration)
        }
        if let blocked = ud.stringArray(forKey: "blemmi.blockedDomains") {
            blockedDomains = blocked
        }
        restrictToAllowedApps = ud.bool(forKey: "blemmi.restrictToAllowedApps")
        if let rawSort = ud.string(forKey: "blemmi.appSortOrder"),
           let order = AppSortOrder(rawValue: rawSort) {
            appSortOrder = order
        }
        if let rawScenarios = ud.stringArray(forKey: "blemmi.enabledScenarios") {
            enabledScenarios = rawScenarios.compactMap { BlockingScenario(rawValue: $0) }
            escalation.enabledScenarios = enabledScenarios
        }
        if let rawExits = ud.stringArray(forKey: "blemmi.enabledExits") {
            enabledExits = rawExits.compactMap { ExitChoreography(rawValue: $0) }
            escalation.enabledExits = enabledExits
        }
        if let domains = ud.stringArray(forKey: "blemmi.allowedDomains") {
            allowedDomains = domains
        }
        allowAllSitesInAllowedBrowsers = ud.bool(forKey: "blemmi.allowAllSites")
        if let rawStrict = ud.string(forKey: "blemmi.strictness"),
           let mode = StrictnessMode(rawValue: rawStrict) {
            strictness = mode
        }
        if ud.object(forKey: "blemmi.playSounds") != nil {
            playSounds = ud.bool(forKey: "blemmi.playSounds")
        }
        if ud.object(forKey: "blemmi.dimScreen") != nil {
            dimScreenOnDistraction = ud.bool(forKey: "blemmi.dimScreen")
        }
        if ud.object(forKey: "blemmi.saveSessionHistory") != nil {
            saveSessionHistory = ud.bool(forKey: "blemmi.saveSessionHistory")
        }
        if let data = ud.data(forKey: "blemmi.selectedApps"),
           let apps = try? JSONDecoder().decode([AllowedApp].self, from: data) {
            selectedApps = apps
        }
    }
}
