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

/// Floating corner companion (Blemmi) that works calmly beside you or scolds when distracted.
@MainActor
struct CornerCompanionView: View {
    @Bindable var appState: AppState
    @State private var bobbing = false

    private var isDistracted: Bool {
        appState.escalation.tier >= .warning
    }

    private var isFurious: Bool {
        appState.escalation.tier >= .multiplying
    }

    var body: some View {
        VStack(spacing: 6) {
            if let message = appState.escalation.cornerMessage {
                SpeechBubbleView(text: message, urgent: isDistracted)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }

            CharacterSpriteView(
                character: appState.escalation.cornerCharacter,
                size: isFurious ? 132 : 116
            )
            .rotationEffect(.degrees(bobbing ? (isFurious ? 5 : 1.5) : (isFurious ? -5 : -1.5)))
            .offset(y: bobbing ? (isFurious ? -6 : -3) : 2)
            .shadow(color: .black.opacity(0.26), radius: 8, x: 0, y: 4)
            .onTapGesture {
                if isDistracted {
                    appState.pokeFigure()
                }
            }

            // Compact live pill
            HStack(spacing: 8) {
                if appState.isPreviewRunning {
                    Text("Preview")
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
                    if isDistracted {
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
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: appState.escalation.cornerCharacter)
        .animation(.easeInOut(duration: 0.2), value: appState.escalation.cornerMessage)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                bobbing = true
            }
        }
    }
}

/// Floating spawned medieval figure (Blemmi, gargoyle, or bestiary monster).
@MainActor
struct SwarmFigureView: View {
    let figure: SpawnedFigure
    let onPoke: @MainActor () -> Void
    let onReturn: @MainActor () -> Void

    @State private var appeared = false
    @State private var sway = false

    var body: some View {
        VStack(spacing: 5) {
            SpeechBubbleView(text: figure.caption, urgent: true)

            CharacterSpriteView(
                character: figure.character,
                size: 138 * figure.scale,
                flipped: figure.isFlipped
            )
            .rotationEffect(.degrees(figure.tiltDegrees + (sway ? 3.0 : -3.0)))
            .offset(y: sway ? -4 : 3)
            .shadow(color: .black.opacity(0.34), radius: 10, x: 0, y: 5)
            .onTapGesture {
                onPoke()
            }
            .contextMenu {
                Button("Back to work") {
                    onReturn()
                }
                Button("Poke (adds another)") {
                    onPoke()
                }
            }
        }
        .padding(10)
        .scaleEffect(appeared ? 1.0 : 0.25)
        .opacity(appeared ? 1.0 : 0.0)
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.62)) {
                appeared = true
            }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                sway = true
            }
        }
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
        .animation(.easeInOut(duration: 0.6), value: opacity)
    }
}
