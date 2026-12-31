import AppKit
import SwiftUI
import BlemmiCore

/// Manages floating borderless macOS NSPanels for the corner Blemmi, dimming vignette,
/// and full-screen click-through choreography stage.
@MainActor
final class OverlayCoordinator {
    static let companionWidth: CGFloat = 260
    static let companionHeight: CGFloat = 320

    private weak var appState: AppState?
    private var companionPanel: NSPanel?
    private var stagePanel: NSPanel?
    private var dimmerPanels: [NSPanel] = []

    func bind(appState: AppState) {
        self.appState = appState
    }

    func showCompanion() {
        guard let appState else { return }
        if companionPanel == nil {
            let panel = makeFloatingPanel(
                rect: defaultCompanionRect(),
                level: .statusBar,
                ignoresMouseEvents: false,
                movable: true
            )
            let hosting = NSHostingView(rootView: CornerCompanionView(appState: appState))
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = hosting
            companionPanel = panel
        }
        clampCompanionToVisibleScreen()
        companionPanel?.orderFrontRegardless()
    }

    func syncOverlays(from state: AppState) {
        self.appState = state

        // 1. Keep companion visible during session, preview, or active exit choreography
        let active = state.isSessionActive || state.isPreviewRunning || state.escalation.isExiting
        if active {
            showCompanion()
        } else {
            hideAll()
            return
        }

        // 2. Dimmer overlay across screens (Candlelight always dims to block the screen behind candles)
        let dimEnabled = state.activeConfig?.dimScreenOnDistraction ?? state.dimScreenOnDistraction
        let forceForCandlelight = state.escalation.activeScenario == .candlelight
        let dimOpacity = (dimEnabled || forceForCandlelight) ? state.escalation.effectiveDimOpacity : 0.0
        updateDimmers(visible: dimOpacity > 0.001, state: state)

        // 3. Keep companion anchored safely inside the visible screen and sync its position for Candlelight launches
        clampCompanionToVisibleScreen()
        syncCornerPosition(into: state)

        // 4. Full-screen transparent choreography stage (click-through so Mac stays usable)
        updateStage(visible: state.escalation.hasStageVisuals, state: state)

        // Keep corner companion above dimmer and stage
        companionPanel?.orderFrontRegardless()
    }

    private func clampCompanionToVisibleScreen() {
        guard let panel = companionPanel else { return }
        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var frame = panel.frame

        let needsResize = abs(frame.size.width - Self.companionWidth) > 1.0 || abs(frame.size.height - Self.companionHeight) > 1.0
        if needsResize {
            // Preserve bottom-left anchor when restoring fixed size so Blemmi never shifts downward
            frame.size = NSSize(width: Self.companionWidth, height: Self.companionHeight)
        }

        let minX = visibleFrame.minX + 8
        let maxX = max(minX, visibleFrame.maxX - frame.size.width - 8)
        let minY = visibleFrame.minY + 8
        let maxY = max(minY, visibleFrame.maxY - frame.size.height - 8)

        let clampedX = min(max(frame.origin.x, minX), maxX)
        let clampedY = min(max(frame.origin.y, minY), maxY)

        if needsResize || abs(clampedX - frame.origin.x) > 0.5 || abs(clampedY - frame.origin.y) > 0.5 {
            frame.origin.x = clampedX
            frame.origin.y = clampedY
            panel.setFrame(frame, display: true)
        }
    }

    private func syncCornerPosition(into state: AppState) {
        guard let compFrame = companionPanel?.frame else { return }
        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        let stageFrame = stagePanel?.frame ?? targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        guard stageFrame.width > 1, stageFrame.height > 1 else { return }

        let spriteCenterX = compFrame.origin.x + compFrame.size.width * 0.5
        let spriteCenterY = compFrame.origin.y + 110.0
        let normX = max(0.05, min(0.95, Double((spriteCenterX - stageFrame.origin.x) / stageFrame.width)))
        let normY = max(0.05, min(0.95, 1.0 - Double((spriteCenterY - stageFrame.origin.y) / stageFrame.height)))
        state.escalation.cornerOriginX = normX
        state.escalation.cornerOriginY = normY
    }

    func hideAll() {
        companionPanel?.orderOut(nil)
        companionPanel = nil

        stagePanel?.orderOut(nil)
        stagePanel = nil

        for panel in dimmerPanels {
            panel.orderOut(nil)
        }
        dimmerPanels.removeAll()
    }

    // MARK: - Private Helpers

    private func updateStage(visible: Bool, state: AppState) {
        guard visible else {
            if stagePanel != nil {
                stagePanel?.orderOut(nil)
                stagePanel = nil
            }
            return
        }

        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        if let panel = stagePanel {
            if panel.frame != visibleFrame {
                panel.setFrame(visibleFrame, display: false)
            }
            panel.orderFrontRegardless()
        } else {
            let panel = makeFloatingPanel(
                rect: visibleFrame,
                level: .statusBar,
                ignoresMouseEvents: true,
                movable: false
            )
            let hosting = NSHostingView(rootView: StageOverlayView(appState: state))
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = hosting
            panel.orderFrontRegardless()
            stagePanel = panel
        }
    }

    private func updateDimmers(visible: Bool, state: AppState) {
        guard visible else {
            if !dimmerPanels.isEmpty {
                for panel in dimmerPanels {
                    panel.orderOut(nil)
                }
                dimmerPanels.removeAll()
            }
            return
        }

        let screens = NSScreen.screens
        let needsRebuild = dimmerPanels.count != screens.count
        if needsRebuild {
            for panel in dimmerPanels {
                panel.orderOut(nil)
            }
            dimmerPanels = screens.map { screen in
                let panel = makeFloatingPanel(
                    rect: screen.frame,
                    level: .floating,
                    ignoresMouseEvents: true,
                    movable: false
                )
                let hosting = NSHostingView(rootView: CloisterDimmerView(appState: state))
                hosting.wantsLayer = true
                hosting.layer?.backgroundColor = NSColor.clear.cgColor
                panel.contentView = hosting
                return panel
            }
        }

        for (index, screen) in screens.enumerated() {
            let panel = dimmerPanels[index]
            if panel.frame != screen.frame {
                panel.setFrame(screen.frame, display: false)
            }
            panel.orderFrontRegardless()
        }
    }

    private func defaultCompanionRect() -> NSRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(
            x: frame.maxX - Self.companionWidth - 20,
            y: frame.minY + 20,
            width: Self.companionWidth,
            height: Self.companionHeight
        )
    }

    private func makeFloatingPanel(
        rect: NSRect,
        level: NSWindow.Level,
        ignoresMouseEvents: Bool,
        movable: Bool
    ) -> NSPanel {
        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = level
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = ignoresMouseEvents
        panel.isMovableByWindowBackground = movable
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        return panel
    }
}
