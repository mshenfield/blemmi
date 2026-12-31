import SwiftUI
import BlemmiCore

/// Parchment speech bubble styled after medieval marginalia captions.
@MainActor
struct SpeechBubbleView: View {
    let text: String
    var urgent: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(urgent ? Color(red: 0.55, green: 0.08, blue: 0.06) : Color(red: 0.16, green: 0.12, blue: 0.09))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0.98, green: 0.95, blue: 0.88))
                    .shadow(color: .black.opacity(0.28), radius: 6, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        urgent ? Color(red: 0.72, green: 0.16, blue: 0.12) : Color(red: 0.24, green: 0.18, blue: 0.13),
                        lineWidth: 1.8
                    )
            )
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 210)
    }
}

/// Floating corner companion (Blemmi) driven by the crisp zero-fade cel Hub-Pose Transition Graph.
/// Pinned to a fixed 260x320 bottom-aligned frame so standing up or showing a speech bubble grows
/// upward inside the panel and never shifts Blemmi below the bottom edge of the screen.
@MainActor
struct CornerCompanionView: View {
    @Bindable var appState: AppState

    private var isDistracted: Bool {
        appState.escalation.tier >= .warning
    }

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)

            if let message = appState.escalation.cornerMessage {
                SpeechBubbleView(text: message, urgent: isDistracted)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }

            // Fixed-height bottom-aligned sprite stage so standing up grows UPWARD with feet locked in place
            ZStack(alignment: .bottom) {
                CharacterSpriteView(
                    character: appState.escalation.cornerCharacter,
                    size: 126 * appState.escalation.cornerScale,
                    clipFrame: appState.escalation.cornerClipFrame
                )
                .scaleEffect(
                    x: appState.escalation.cornerScaleX,
                    y: appState.escalation.cornerScaleY,
                    anchor: .bottom
                )
                .shadow(color: .black.opacity(0.26), radius: 8, x: 0, y: 4)
            }
            .frame(width: 170, height: 162, alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture {
                appState.clickCompanion()
            }

            // Compact live pill
            HStack(spacing: 8) {
                if appState.isPreviewRunning {
                    Text(appState.previewLabel)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                    Button("Stop") {
                        appState.stopPreview()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(red: 0.99, green: 0.82, blue: 0.55))
                } else {
                    Text(appState.formattedRemainingTime)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                    if let task = appState.activeConfig?.task {
                        Text(task)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: 110)
                    }
                    if isDistracted, appState.activeConfig?.blockingMode == .allowApps {
                        Button("Back") {
                            appState.returnToAllowedApp()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color(red: 0.78, green: 0.18, blue: 0.14)))
                        .foregroundStyle(.white)
                    }
                }
            }
            .foregroundStyle(Color(red: 0.97, green: 0.94, blue: 0.88))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color(red: 0.16, green: 0.13, blue: 0.11).opacity(0.92))
                    .shadow(color: .black.opacity(0.32), radius: 6, x: 0, y: 2)
            )
            .overlay(
                Capsule()
                    .stroke(Color(red: 0.85, green: 0.74, blue: 0.55).opacity(0.45), lineWidth: 1)
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(
            width: OverlayCoordinator.companionWidth,
            height: OverlayCoordinator.companionHeight,
            alignment: .bottom
        )
        .animation(.easeInOut(duration: 0.16), value: appState.escalation.cornerMessage)
    }
}

/// Full-screen transparent click-through stage rendering smooth 30 Hz choreography:
/// corner-launched candle flames, growing stacks, and dismissal exits.
@MainActor
struct StageOverlayView: View {
    @Bindable var appState: AppState

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(appState.escalation.stageActors) { actor in
                    let spriteSize = EscalationEngine.baseSpritePoints * actor.scale
                    VStack(spacing: 4) {
                        if let caption = actor.caption {
                            SpeechBubbleView(text: caption, urgent: true)
                        }
                        ZStack {
                            if actor.hasCandleGlow {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: [
                                                Color(red: 1.0, green: 0.84, blue: 0.44).opacity(0.72),
                                                Color(red: 0.96, green: 0.58, blue: 0.18).opacity(0.34),
                                                .clear
                                            ],
                                            center: .center,
                                            startRadius: 6,
                                            endRadius: spriteSize * 1.05
                                        )
                                    )
                                    .frame(width: spriteSize * 2.05, height: spriteSize * 2.05)
                                    .offset(y: actor.orbPhase > 0.5 ? 0 : -spriteSize * 0.16)
                            }

                            // Glowing golden candle flame floating out from corner Blemmi before expanding into a candle
                            if actor.orbPhase > 0.01 {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: [
                                                Color(red: 1.0, green: 0.98, blue: 0.86),
                                                Color(red: 1.0, green: 0.78, blue: 0.28).opacity(0.90),
                                                .clear
                                            ],
                                            center: .center,
                                            startRadius: 2,
                                            endRadius: max(20, spriteSize * 0.48)
                                        )
                                    )
                                    .frame(width: max(40, spriteSize * 0.96), height: max(40, spriteSize * 0.96))
                                    .opacity(actor.orbPhase)
                            }

                            let spriteOpacity = max(0.0, 1.0 - actor.orbPhase)
                            if spriteOpacity > 0.01 {
                                CharacterSpriteView(
                                    character: actor.sprite,
                                    size: spriteSize,
                                    flipped: actor.isFlipped
                                )
                                .scaleEffect(x: actor.scaleX, y: actor.scaleY, anchor: .bottom)
                                .rotationEffect(.degrees(actor.rotationDegrees))
                                .shadow(color: .black.opacity(0.35), radius: 10, x: 0, y: 4)
                                .opacity(spriteOpacity)
                            }
                        }
                    }
                    .opacity(actor.opacity)
                    .position(
                        x: actor.x * geo.size.width + actor.offsetX,
                        y: actor.y * geo.size.height + actor.offsetY
                    )
                    .zIndex(actor.zIndex)
                    .animation(.linear(duration: 0.036), value: actor.x)
                    .animation(.linear(duration: 0.036), value: actor.y)
                    .animation(.linear(duration: 0.036), value: actor.offsetX)
                    .animation(.linear(duration: 0.036), value: actor.offsetY)
                    .animation(.linear(duration: 0.036), value: actor.scale)
                    .animation(.linear(duration: 0.036), value: actor.rotationDegrees)
                    .animation(.easeInOut(duration: 0.14), value: actor.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

/// Full-screen click-through cloister blackout / twilight dimmer reactive to AppState.
/// During Candlelight, darkens to near-opaque medieval midnight (0.96) so the distracting screen
/// behind the sea of flickering beeswax candles is genuinely obscured.
@MainActor
struct CloisterDimmerView: View {
    @Bindable var appState: AppState

    private var effectiveOpacity: Double {
        let dimEnabled = appState.activeConfig?.dimScreenOnDistraction ?? appState.dimScreenOnDistraction
        let forceForCandlelight = appState.escalation.activeScenario == .candlelight
        return (dimEnabled || forceForCandlelight) ? appState.escalation.effectiveDimOpacity : 0.0
    }

    var body: some View {
        let op = effectiveOpacity
        ZStack {
            Color(red: 0.04, green: 0.025, blue: 0.02)
                .opacity(op)
            RadialGradient(
                colors: [
                    Color(red: 0.09, green: 0.05, blue: 0.02).opacity(op * 0.45),
                    Color(red: 0.06, green: 0.02, blue: 0.015).opacity(min(0.98, op * 0.85))
                ],
                center: .center,
                startRadius: 160,
                endRadius: 960
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.25), value: op)
    }
}
