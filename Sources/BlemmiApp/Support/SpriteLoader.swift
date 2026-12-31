import AppKit
import SwiftUI
import BlemmiCore

/// Loads bundled medieval character PNGs and 12-16 fps sprite-sheet clip strips from
/// either the packaged .app or SwiftPM resource bundle.
@MainActor
final class SpriteLoader {
    static let shared = SpriteLoader()
    private var cache: [String: NSImage] = [:]
    private var clipFramesCache: [AnimationClipID: [NSImage]] = [:]

    private init() {}

    func nsImage(for character: CharacterID) -> NSImage? {
        nsImage(named: character.spriteName)
    }

    func nsImage(named name: String) -> NSImage? {
        if let cached = cache[name] {
            return cached
        }
        guard let url = resolveResourceURL(name: name, subdirectory: "Sprites"),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        cache[name] = img
        return img
    }

    /// Returns a pre-sliced frame image from a 12-16 fps horizontal sprite-sheet strip.
    func clipFrameImage(for frame: AnimationFrame) -> NSImage? {
        let frames = loadClipFrames(for: frame.clip)
        guard !frames.isEmpty else { return nil }
        let idx = max(0, min(frames.count - 1, frame.frameIndex))
        return frames[idx]
    }

    private func loadClipFrames(for clip: AnimationClipID) -> [NSImage] {
        if let cached = clipFramesCache[clip] {
            return cached
        }
        guard let url = resolveResourceURL(name: clip.rawValue, subdirectory: "Sprites/Clips"),
              let stripImage = NSImage(contentsOf: url),
              let cgStrip = stripImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return []
        }

        let count = max(1, clip.frameCount)
        let frameWidth = cgStrip.width / count
        let frameHeight = cgStrip.height
        guard frameWidth > 0, frameHeight > 0 else { return [] }

        var sliced: [NSImage] = []
        sliced.reserveCapacity(count)
        let logicalSize = NSSize(width: frameWidth, height: frameHeight)

        for i in 0..<count {
            let rect = CGRect(x: i * frameWidth, y: 0, width: frameWidth, height: frameHeight)
            if let cropped = cgStrip.cropping(to: rect) {
                sliced.append(NSImage(cgImage: cropped, size: logicalSize))
            }
        }
        clipFramesCache[clip] = sliced
        return sliced
    }

    private func resolveResourceURL(name: String, subdirectory: String) -> URL? {
        let mainCandidates: [URL?] = [
            Bundle.main.url(forResource: name, withExtension: "png", subdirectory: subdirectory),
            Bundle.main.resourceURL?.appendingPathComponent("\(subdirectory)/\(name).png"),
            Bundle.main.resourceURL?.appendingPathComponent("Blemmi_BlemmiApp.bundle/\(subdirectory)/\(name).png")
        ]
        for case let url? in mainCandidates {
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

        let moduleCandidates: [URL?] = [
            Bundle.module.url(forResource: name, withExtension: "png", subdirectory: subdirectory),
            Bundle.module.url(forResource: name, withExtension: "png")
        ]
        for case let url? in moduleCandidates {
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }
}

/// Reusable SwiftUI view rendering either a fluid 12-16 fps clip frame or a static medieval sprite.
@MainActor
struct CharacterSpriteView: View {
    let character: CharacterID
    var size: CGFloat = 120
    var flipped: Bool = false
    var smoothCrossfade: Bool = false
    var clipFrame: AnimationFrame? = nil

    var body: some View {
        Group {
            if let clipFrame, let frameImg = SpriteLoader.shared.clipFrameImage(for: clipFrame) {
                Image(nsImage: frameImg)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .scaleEffect(x: flipped ? -1 : 1, y: 1)
            } else if let nsImage = SpriteLoader.shared.nsImage(for: character) {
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
        .animation(
            (clipFrame == nil && smoothCrossfade) ? .easeInOut(duration: 0.12) : nil,
            value: character
        )
    }
}
