import AppKit
import SwiftUI
import BlemmiCore

/// Loads bundled medieval character PNGs from either the packaged .app or SwiftPM resource bundle.
@MainActor
final class SpriteLoader {
    static let shared = SpriteLoader()
    private var cache: [String: NSImage] = [:]

    private init() {}

    func nsImage(for character: CharacterID) -> NSImage? {
        nsImage(named: character.spriteName)
    }

    func nsImage(named name: String) -> NSImage? {
        if let cached = cache[name] {
            return cached
        }

        let mainCandidates: [URL?] = [
            Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Sprites"),
            Bundle.main.resourceURL?.appendingPathComponent("Sprites/\(name).png"),
            Bundle.main.resourceURL?.appendingPathComponent("Blemmi_BlemmiApp.bundle/Sprites/\(name).png")
        ]

        for case let url? in mainCandidates {
            if FileManager.default.fileExists(atPath: url.path),
               let img = NSImage(contentsOf: url) {
                cache[name] = img
                return img
            }
        }

        // Fallback for `swift run` development builds outside a .app bundle
        let moduleCandidates: [URL?] = [
            Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Sprites"),
            Bundle.module.url(forResource: name, withExtension: "png")
        ]
        for case let url? in moduleCandidates {
            if FileManager.default.fileExists(atPath: url.path),
               let img = NSImage(contentsOf: url) {
                cache[name] = img
                return img
            }
        }
        return nil
    }
}

/// Reusable SwiftUI view rendering a medieval character sprite cleanly.
@MainActor
struct CharacterSpriteView: View {
    let character: CharacterID
    var size: CGFloat = 120
    var flipped: Bool = false
    var smoothCrossfade: Bool = false

    var body: some View {
        Group {
            if let nsImage = SpriteLoader.shared.nsImage(for: character) {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .scaleEffect(x: flipped ? -1 : 1, y: 1)
                    .id(smoothCrossfade ? character.rawValue : "static")
                    .transition(smoothCrossfade ? .opacity : .identity)
            } else {
                Image(systemName: "shield.lefthalf.filled")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundStyle(.secondary)
                    .padding(size * 0.2)
            }
        }
        .frame(width: size, height: size)
        .animation(smoothCrossfade ? .easeInOut(duration: 0.12) : nil, value: character)
    }
}
