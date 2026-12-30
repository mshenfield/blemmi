import AppKit
import BlemmiCore

/// Subtle macOS native sound cues for admonition tiers and session completion.
@MainActor
enum SoundEffects {
    static func play(for tier: EscalationTier, enabled: Bool) {
        guard enabled else { return }
        let soundName: String
        switch tier {
        case .calm:
            return
        case .warning:
            soundName = "Tink"
        case .admonition:
            soundName = "Funk"
        case .multiplying:
            soundName = "Basso"
        case .siege:
            soundName = "Sosumi"
        }
        if let sound = NSSound(named: NSSound.Name(soundName)) {
            sound.volume = 0.45
            sound.play()
        }
    }

    static func playComplete(enabled: Bool) {
        guard enabled else { return }
        if let sound = NSSound(named: NSSound.Name("Glass")) {
            sound.volume = 0.55
            sound.play()
        }
    }

    static func playPoke(enabled: Bool) {
        guard enabled else { return }
        if let sound = NSSound(named: NSSound.Name("Pop")) {
            sound.volume = 0.45
            sound.play()
        }
    }
}
