import AppKit
import SwiftUI
import BlemmiCore

/// Manages floating borderless macOS NSPanels for the corner Blemmi, dimming vignette,
/// and full-screen click-through choreography stage.
@MainActor
final class OverlayCoordinator {
    private weak var appState: AppState?
    private var companionPanel: NSPanel?
    private var stagePanel: NSPanel?
    private var dimmerPanels: [NSPanel] = []
    private var globalMouseMonitor: Any?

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
        if globalMouseMonitor == nil {
            globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, let state = self.appState else { return }
                    if state.escalation.activeScenario == .cursorCreep && state.escalation.tier >= .admonition {
                        state.escalation.notifyCursorClick()
                        self.syncOverlays(from: state)
                    }
                }
            }
        }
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

        // 2. Dimmer overlay across screens
        let dimEnabled = state.activeConfig?.dimScreenOnDistraction ?? state.dimScreenOnDistraction
        let dimOpacity = dimEnabled ? state.escalation.effectiveDimOpacity : 0.0
        updateDimmers(opacity: dimOpacity)

        // 3. Keep stage engine synced with the corner Blemmi's position and live mouse cursor
        syncCornerAndCursorPositions(into: state)

        // 4. Full-screen transparent choreography stage (click-through so Mac stays usable)
        updateStage(visible: state.escalation.hasStageVisuals, state: state)

        // Keep corner companion above dimmer and stage
        companionPanel?.orderFrontRegardless()
    }

    private func syncCornerAndCursorPositions(into state: AppState) {
        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        let stageFrame = stagePanel?.frame ?? targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        guard stageFrame.width > 1, stageFrame.height > 1 else { return }

        if let compFrame = companionPanel?.frame {
            let spriteCenterX = compFrame.origin.x + compFrame.size.width * 0.5
            let spriteCenterY = compFrame.origin.y + 105.0
            let normX = max(0.05, min(0.95, Double((spriteCenterX - stageFrame.origin.x) / stageFrame.width)))
            let normY = max(0.05, min(0.95, 1.0 - Double((spriteCenterY - stageFrame.origin.y) / stageFrame.height)))
            state.escalation.cornerOriginX = normX
            state.escalation.cornerOriginY = normY
        }

        let mouse = NSEvent.mouseLocation
        let cursorNormX = max(0.02, min(0.98, Double((mouse.x - stageFrame.origin.x) / stageFrame.width)))
        let cursorNormY = max(0.02, min(0.98, 1.0 - Double((mouse.y - stageFrame.origin.y) / stageFrame.height)))
        state.escalation.cursorX = cursorNormX
        state.escalation.cursorY = cursorNormY
    }

    func hideAll() {
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
            globalMouseMonitor = nil
        }

        companionPanel?.orderOut(nil)
        companionPanel = nil

        stagePanel?.orderOut(nil)
        stagePanel = nil

        for panel in dimmerPanels {
            panel.orderOut(nil)
        }
        dimmerPanels.removeAll()
        lastDimOpacity = 0.0
    }

    // MARK: - Private Helpers

    private var lastDimOpacity: Double = 0.0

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

    private func updateDimmers(opacity: Double) {
        if opacity <= 0.001 {
            if !dimmerPanels.isEmpty {
                for panel in dimmerPanels {
                    panel.orderOut(nil)
                }
                dimmerPanels.removeAll()
            }
            lastDimOpacity = 0.0
            return
        }

        let screens = NSScreen.screens
        let needsRebuild = dimmerPanels.count != screens.count
        if needsRebuild {
            for panel in dimmerPanels {
                panel.orderOut(nil)
            }
            dimmerPanels = screens.map { screen in
                makeFloatingPanel(
                    rect: screen.frame,
                    level: .floating,
                    ignoresMouseEvents: true,
                    movable: false
                )
            }
        }

        if needsRebuild || abs(lastDimOpacity - opacity) > 0.001 {
            lastDimOpacity = opacity
            for (index, screen) in screens.enumerated() {
                let panel = dimmerPanels[index]
                panel.setFrame(screen.frame, display: false)
                let hosting = NSHostingView(rootView: CloisterDimmerView(opacity: opacity))
                hosting.wantsLayer = true
                hosting.layer?.backgroundColor = NSColor.clear.cgColor
                panel.contentView = hosting
                panel.orderFrontRegardless()
            }
        }
    }

    private func defaultCompanionRect() -> NSRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width: CGFloat = 240
        let height: CGFloat = 250
        return NSRect(
            x: frame.maxX - width - 20,
            y: frame.minY + 20,
            width: width,
            height: height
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
