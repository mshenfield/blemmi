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

/// Floating corner companion (Blemmi) driven by the 12-16 fps Hub-Pose Transition Graph.
/// Clicking Blemmi in any state triggers a seamless click reaction (concerned look up, club shake, or candle snuff).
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

            CharacterSpriteView(
                character: appState.escalation.cornerCharacter,
                size: 126 * appState.escalation.cornerScale,
                smoothCrossfade: true,
                clipFrame: appState.escalation.cornerClipFrame
            )
            .scaleEffect(
                x: appState.escalation.cornerScaleX,
                y: appState.escalation.cornerScaleY,
                anchor: .bottom
            )
            .shadow(color: .black.opacity(0.26), radius: 8, x: 0, y: 4)
            .onTapGesture {
                appState.clickCompanion()
            }
            .animation(.easeInOut(duration: 0.08), value: appState.escalation.cornerScale)
            .animation(.easeInOut(duration: 0.08), value: appState.escalation.cornerScaleX)
            .animation(.easeInOut(duration: 0.08), value: appState.escalation.cornerScaleY)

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
        .padding(14)
        .animation(.easeInOut(duration: 0.16), value: appState.escalation.cornerMessage)
    }
}

/// Scalable High Gothic illuminated manuscript border that creeps inward from all four edges,
/// adapting cleanly to any window or display size and aspect ratio.
@MainActor
struct BorderCreepOverlayView: View {
    let progress: Double
    let time: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minDim = min(w, h)
            let p = max(0.0, min(1.0, progress))
            let sway = sin(time * 1.15) * 4.0 * p

            ZStack {
                // Soft burnished parchment & gold-leaf edge vignette creeping inward
                RoundedRectangle(cornerRadius: 0)
                    .stroke(
                        Color(red: 0.88, green: 0.78, blue: 0.56).opacity(0.36 * p),
                        lineWidth: minDim * 0.44 * p
                    )

                // Three progressive layers of illuminated edge vines along all 4 sides
                if let edgeImg = SpriteLoader.shared.nsImage(for: .vineEdgeGothic) {
                    let stripThickness = max(56.0, minDim * (0.14 + 0.08 * p))
                    let maxReachX = w * 0.40
                    let maxReachY = h * 0.40

                    ForEach(0..<3, id: \.self) { ring in
                        let ringStart = Double(ring) * 0.26
                        let ringP = max(0.0, min(1.0, (p - ringStart) / max(0.24, 1.0 - ringStart)))
                        if ringP > 0.01 {
                            let insetY = -stripThickness * 0.6 + (Double(ring) * 0.28 + ringP * 0.42) * maxReachY * 0.85
                            let insetX = -stripThickness * 0.6 + (Double(ring) * 0.28 + ringP * 0.42) * maxReachX * 0.85
                            let ringScale = 1.0 - Double(ring) * 0.08
                            let ringOpacity = min(1.0, ringP * 1.45)

                            // Top edge vine
                            Image(nsImage: edgeImg)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: w * (1.02 - Double(ring) * 0.08), height: stripThickness * ringScale)
                                .scaleEffect(x: ring % 2 == 1 ? -1 : 1, y: 1)
                                .position(x: w * 0.5 + sway * (ring % 2 == 0 ? 1 : -1), y: insetY)
                                .opacity(ringOpacity)

                            // Bottom edge vine
                            Image(nsImage: edgeImg)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: w * (1.02 - Double(ring) * 0.08), height: stripThickness * ringScale)
                                .scaleEffect(x: ring % 2 == 0 ? -1 : 1, y: -1)
                                .position(x: w * 0.5 - sway * (ring % 2 == 0 ? 1 : -1), y: h - insetY)
                                .opacity(ringOpacity)

                            // Left edge vine (rotated 90°)
                            Image(nsImage: edgeImg)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: h * (1.02 - Double(ring) * 0.08), height: stripThickness * ringScale)
                                .rotationEffect(.degrees(90))
                                .scaleEffect(x: 1, y: ring % 2 == 1 ? -1 : 1)
                                .position(x: insetX, y: h * 0.5 + sway)
                                .opacity(ringOpacity)

                            // Right edge vine (rotated -90°)
                            Image(nsImage: edgeImg)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: h * (1.02 - Double(ring) * 0.08), height: stripThickness * ringScale)
                                .rotationEffect(.degrees(-90))
                                .scaleEffect(x: 1, y: ring % 2 == 0 ? -1 : 1)
                                .position(x: w - insetX, y: h * 0.5 - sway)
                                .opacity(ringOpacity)
                        }
                    }
                }

                // Four illuminated L-corner acanthus ornaments growing inward from every corner
                if let cornerImg = SpriteLoader.shared.nsImage(for: .vineCornerGothic) {
                    let cornerSize = minDim * (0.28 + 0.44 * p)
                    let pullIn = minDim * 0.08 * p
                    let cornerOpacity = min(1.0, p * 2.2)

                    // Top-left
                    Image(nsImage: cornerImg)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: cornerSize, height: cornerSize)
                        .position(x: cornerSize * 0.5 - (1.0 - p) * cornerSize * 0.45 + pullIn,
                                  y: cornerSize * 0.5 - (1.0 - p) * cornerSize * 0.45 + pullIn)
                        .opacity(cornerOpacity)

                    // Top-right (mirrored X)
                    Image(nsImage: cornerImg)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(x: -1, y: 1)
                        .frame(width: cornerSize, height: cornerSize)
                        .position(x: w - cornerSize * 0.5 + (1.0 - p) * cornerSize * 0.45 - pullIn,
                                  y: cornerSize * 0.5 - (1.0 - p) * cornerSize * 0.45 + pullIn)
                        .opacity(cornerOpacity)

                    // Bottom-left (mirrored Y)
                    Image(nsImage: cornerImg)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(x: 1, y: -1)
                        .frame(width: cornerSize, height: cornerSize)
                        .position(x: cornerSize * 0.5 - (1.0 - p) * cornerSize * 0.45 + pullIn,
                                  y: h - cornerSize * 0.5 + (1.0 - p) * cornerSize * 0.45 - pullIn)
                        .opacity(cornerOpacity)

                    // Bottom-right (mirrored X & Y)
                    Image(nsImage: cornerImg)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(x: -1, y: -1)
                        .frame(width: cornerSize, height: cornerSize)
                        .position(x: w - cornerSize * 0.5 + (1.0 - p) * cornerSize * 0.45 - pullIn,
                                  y: h - cornerSize * 0.5 + (1.0 - p) * cornerSize * 0.45 - pullIn)
                        .opacity(cornerOpacity)
                }
            }
            .frame(width: w, height: h)
            .shadow(color: .black.opacity(0.28), radius: 8, x: 0, y: 3)
        }
        .ignoresSafeArea()
    }
}

/// Full-screen transparent click-through stage rendering smooth 30 Hz choreography:
/// illuminated border creep, corner-launched candle flames, cursor creepers, growing stacks, and exits.
@MainActor
struct StageOverlayView: View {
    @Bindable var appState: AppState

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if appState.escalation.borderCreepProgress > 0.005 {
                    BorderCreepOverlayView(
                        progress: appState.escalation.borderCreepProgress,
                        time: appState.escalation.borderCreepTime
                    )
                    .zIndex(0.5)
                }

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
                                                Color(red: 1.0, green: 0.84, blue: 0.44).opacity(0.54),
                                                Color(red: 0.96, green: 0.62, blue: 0.22).opacity(0.22),
                                                .clear
                                            ],
                                            center: .center,
                                            startRadius: 4,
                                            endRadius: spriteSize * 0.92
                                        )
                                    )
                                    .frame(width: spriteSize * 1.85, height: spriteSize * 1.85)
                                    .offset(y: actor.orbPhase > 0.5 ? 0 : -spriteSize * 0.16)
                            }

                            // Glowing golden candle flame floating out from corner Blemmi before expanding into a candle
                            if actor.orbPhase > 0.01 {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: [
                                                Color(red: 1.0, green: 0.98, blue: 0.86),
                                                Color(red: 1.0, green: 0.78, blue: 0.28).opacity(0.85),
                                                .clear
                                            ],
                                            center: .center,
                                            startRadius: 2,
                                            endRadius: max(18, spriteSize * 0.46)
                                        )
                                    )
                                    .frame(width: max(36, spriteSize * 0.92), height: max(36, spriteSize * 0.92))
                                    .opacity(actor.orbPhase)
                            }

                            let spriteOpacity = max(0.0, 1.0 - actor.orbPhase)
                            if spriteOpacity > 0.01 {
                                CharacterSpriteView(
                                    character: actor.sprite,
                                    size: spriteSize,
                                    flipped: actor.isFlipped,
                                    smoothCrossfade: actor.sprite.kind == .blemmye
                                )
                                .scaleEffect(x: actor.scaleX, y: actor.scaleY, anchor: .bottom)
                                .rotationEffect(.degrees(actor.rotationDegrees))
                                .shadow(color: .black.opacity(0.30), radius: 9, x: 0, y: 4)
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

/// Full-screen click-through vignette dimming ("flips your lights" / cloister twilight).
@MainActor
struct CloisterDimmerView: View {
    let opacity: Double

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.05, blue: 0.04)
                .opacity(opacity)
            RadialGradient(
                colors: [
                    .clear,
                    Color(red: 0.14, green: 0.04, blue: 0.03).opacity(opacity * 0.75)
                ],
                center: .center,
                startRadius: 200,
                endRadius: 900
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.45), value: opacity)
    }
}
