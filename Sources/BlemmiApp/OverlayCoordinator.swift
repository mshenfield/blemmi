import AppKit
import SwiftUI
import BlemmiCore

/// Manages floating borderless macOS NSPanels for the corner Blemmi, dimming vignette, and multiplying swarm.
@MainActor
final class OverlayCoordinator {
    private weak var appState: AppState?
    private var companionPanel: NSPanel?
    private var dimmerPanels: [NSPanel] = []
    private var swarmPanels: [UUID: NSPanel] = [:]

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
            let rootView = CornerCompanionView(appState: appState)
            let hosting = NSHostingView(rootView: rootView)
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = hosting
            companionPanel = panel
        }
        companionPanel?.orderFrontRegardless()
    }

    func syncOverlays(from state: AppState) {
        self.appState = state

        // 1. Ensure companion is visible during session or preview
        if state.isSessionActive || state.isPreviewRunning {
            showCompanion()
        } else {
            hideAll()
            return
        }

        // 2. Dimmer overlay across screens
        let dimEnabled = state.activeConfig?.dimScreenOnDistraction ?? state.dimScreenOnDistraction
        let dimOpacity = dimEnabled ? state.escalation.tier.dimOpacity : 0.0
        updateDimmers(opacity: dimOpacity)

        // 3. Swarm figures (add new, remove vanished)
        let currentFigures = state.escalation.spawnedFigures
        let validIDs = Set(currentFigures.map(\.id))

        for (id, panel) in swarmPanels where !validIDs.contains(id) {
            panel.orderOut(nil)
            swarmPanels.removeValue(forKey: id)
        }

        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        for figure in currentFigures where swarmPanels[figure.id] == nil {
            let panelSize = NSSize(width: 240, height: 240)
            let originX = visibleFrame.minX + CGFloat(figure.normalizedX) * (visibleFrame.width - panelSize.width)
            let originY = visibleFrame.minY + CGFloat(figure.normalizedY) * (visibleFrame.height - panelSize.height)
            let rect = NSRect(origin: NSPoint(x: originX, y: originY), size: panelSize)

            let panel = makeFloatingPanel(
                rect: rect,
                level: .statusBar,
                ignoresMouseEvents: false,
                movable: true
            )
            let view = SwarmFigureView(
                figure: figure,
                onPoke: { [weak state] in state?.pokeFigure() },
                onReturn: { [weak state] in state?.returnToAllowedApp() }
            )
            let hosting = NSHostingView(rootView: view)
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = hosting
            panel.orderFrontRegardless()
            swarmPanels[figure.id] = panel
        }

        // Keep corner companion on top of the dimmer
        companionPanel?.orderFrontRegardless()
    }

    func hideAll() {
        companionPanel?.orderOut(nil)
        companionPanel = nil

        for panel in dimmerPanels {
            panel.orderOut(nil)
        }
        dimmerPanels.removeAll()

        for panel in swarmPanels.values {
            panel.orderOut(nil)
        }
        swarmPanels.removeAll()
    }

    // MARK: - Private Helpers

    private var lastDimOpacity: Double = 0.0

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
