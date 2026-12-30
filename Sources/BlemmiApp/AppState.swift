import AppKit
import Foundation
import Observation
import BlemmiCore

/// Central observable state coordinating focus sessions, workspace monitoring, escalation, and overlays.
@Observable
@MainActor
final class AppState {
    // MARK: - Draft Configuration (persisted lightly via UserDefaults)
    var draftTask: String = ""
    var draftDurationMinutes: Int = 25
    var selectedApps: [AllowedApp] = []
    var allowedDomains: [String] = []
    var allowAllSitesInAllowedBrowsers: Bool = false
    var strictness: StrictnessMode = .normal
    var playSounds: Bool = true
    var dimScreenOnDistraction: Bool = true
    var saveSessionHistory: Bool = true

    // MARK: - Discovered System Apps
    var discoveredApps: [DiscoveredApp] = []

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
    private var previewSecondsElapsed: Int = 0

    // MARK: - History & Permissions
    var history: [SessionRecord] = []
    var automationPermissionWarning: Bool = false

    // MARK: - Collaborators
    private let evaluator = DistractionEvaluator()
    private let monitor = WorkspaceMonitor()
    private let historyStore: SessionHistoryStore
    let overlayCoordinator = OverlayCoordinator()
    private var tickTimer: Timer?
    private var previewTimer: Timer?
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
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: - Draft Helpers

    func refreshInstalledApps() {
        discoveredApps = InstalledAppsProvider.discoverApps()
    }

    func toggleApp(_ app: AllowedApp) {
        if let idx = selectedApps.firstIndex(where: { $0.bundleID == app.bundleID }) {
            selectedApps.remove(at: idx)
        } else {
            selectedApps.append(app)
        }
        saveDraftPreferences()
    }

    func isAppSelected(_ bundleID: String) -> Bool {
        selectedApps.contains { $0.bundleID == bundleID }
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

    // MARK: - Session Lifecycle

    func startSession() {
        stopPreview()
        let cleanedTask = draftTask.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTask = cleanedTask.isEmpty ? "Focus" : cleanedTask

        // Default to currently selected apps; if none chosen, allow the first running non-Blemmi app so user isn't stuck.
        var apps = selectedApps
        if apps.isEmpty, let fallback = discoveredApps.first(where: { $0.isRunning }) {
            apps = [fallback.asAllowedApp]
        }

        let config = SessionConfig(
            task: finalTask,
            durationSeconds: max(1, draftDurationMinutes) * 60,
            allowedApps: apps,
            allowedDomains: allowedDomains,
            allowAllSitesInAllowedBrowsers: allowAllSitesInAllowedBrowsers,
            strictness: strictness,
            playSounds: playSounds,
            dimScreenOnDistraction: dimScreenOnDistraction
        )

        saveDraftPreferences()
        activeConfig = config
        sessionStartedAt = Date()
        remainingSeconds = config.durationSeconds
        focusedSeconds = 0
        distractedSeconds = 0
        lastEvaluation = .allowed
        escalation = EscalationEngine()
        isSessionActive = true
        vowNotice = nil

        monitor.startObservingAppSwitches { [weak self] in
            self?.evaluateImmediatelyWithoutAdvancingClock()
        }

        overlayCoordinator.bind(appState: self)
        overlayCoordinator.showCompanion()
        overlayCoordinator.syncOverlays(from: self)

        startTickTimer()
        _ = monitor.activatePreferredAllowedApp(from: config.allowedApps)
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

    /// Brings the user back to an allowed application immediately.
    func returnToAllowedApp() {
        if isPreviewRunning {
            stopPreview()
            return
        }
        guard let config = activeConfig else { return }
        _ = monitor.activatePreferredAllowedApp(from: config.allowedApps)
    }

    /// Called when the user clicks a spawned admonisher figure on screen.
    func pokeFigure() {
        let shouldSound = activeConfig?.playSounds ?? playSounds
        if escalation.pokeFigure() != nil {
            SoundEffects.playPoke(enabled: shouldSound)
            overlayCoordinator.syncOverlays(from: self)
        }
    }

    /// Triggers an accelerated 16-second desktop preview so the user can test Blemmi's cast & escalation anytime.
    func togglePreview() {
        if isPreviewRunning {
            stopPreview()
            return
        }
        guard !isSessionActive else { return }
        isPreviewRunning = true
        previewSecondsElapsed = 0
        escalation = EscalationEngine()
        overlayCoordinator.bind(appState: self)
        overlayCoordinator.showCompanion()

        // Step faster (every 0.65s = +2 escalation seconds) so all tiers & cast show quickly.
        let sampleReason = DistractionReason.disallowedSite(appName: "Browser", domain: "distraction.example")
        previewTimer?.invalidate()
        previewTimer = Timer.scheduledTimer(withTimeInterval: 0.65, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPreviewRunning else { return }
                self.previewSecondsElapsed += 2
                if self.previewSecondsElapsed > 30 {
                    // Show recovery moment then stop
                    self.escalation.tick(evaluation: .allowed)
                    self.overlayCoordinator.syncOverlays(from: self)
                    self.previewTimer?.invalidate()
                    self.previewTimer = nil
                    Task { @MainActor [weak self] in
                        try? await Task.sleep(for: .milliseconds(1400))
                        self?.stopPreview()
                    }
                    return
                }
                let cue = self.escalation.tick(evaluation: .distracted(reason: sampleReason))
                if cue {
                    SoundEffects.play(for: self.escalation.tier, enabled: self.playSounds)
                }
                self.overlayCoordinator.syncOverlays(from: self)
            }
        }
        // Trigger first warning tick immediately
        _ = escalation.tick(evaluation: .distracted(reason: sampleReason))
        SoundEffects.play(for: escalation.tier, enabled: playSounds)
        overlayCoordinator.syncOverlays(from: self)
    }

    func stopPreview() {
        previewTimer?.invalidate()
        previewTimer = nil
        if isPreviewRunning {
            isPreviewRunning = false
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

    // MARK: - Private Monitoring Loop

    private func startTickTimer() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleSecondTick()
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

        let needsBrowserURL = !config.allowAllSitesInAllowedBrowsers && !config.allowedDomains.isEmpty
        if let context = monitor.captureActiveContext(shouldInspectBrowserURL: needsBrowserURL) {
            lastActiveApp = AllowedApp(bundleID: context.bundleID, name: context.appName)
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
        let needsBrowserURL = !config.allowAllSitesInAllowedBrowsers && !config.allowedDomains.isEmpty
        if let context = monitor.captureActiveContext(shouldInspectBrowserURL: needsBrowserURL) {
            lastActiveApp = AllowedApp(bundleID: context.bundleID, name: context.appName)
            let evaluation = evaluator.evaluate(context: context, config: config)
            lastEvaluation = evaluation
            if !evaluation.isDistracted && escalation.tier != .calm {
                escalation.tick(evaluation: .allowed)
                overlayCoordinator.syncOverlays(from: self)
            }
        }
    }

    private func teardownSession() {
        tickTimer?.invalidate()
        tickTimer = nil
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
        if savedDuration >= 1 {
            draftDurationMinutes = savedDuration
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
