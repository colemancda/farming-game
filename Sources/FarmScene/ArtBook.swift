import CoreGraphics
import Foundation
import ImageIO
import SpriteKit

/// Finds the picture for each name: `Art/<name>.png` in the bundle if it is
/// there, otherwise a placeholder drawn in code (`Placeholder`). So the game
/// runs with no art at all, and each file dropped into `Art/` replaces its
/// placeholder.
///
/// The art is pixel art, shown with sharp (nearest-neighbor) pixels.
@MainActor
final class ArtBook {
    private var cache: [String: SKTexture] = [:]
    private var missing: Set<String> = []

    /// `size` is in tiles; it only matters for placeholders of big things
    /// (buildings).
    func texture(_ name: String, tiles width: Int = 1, _ height: Int = 1) -> SKTexture {
        if let texture = cache[name] { return texture }
        let image = Self.loadImage(named: name)
            ?? Placeholder.image(name, width: width * 32, height: height * 32)
        let texture = SKTexture(cgImage: image)
        texture.filteringMode = .nearest
        cache[name] = texture
        return texture
    }

    /// The first of `names` that has a picture in `Art/`; the last one
    /// (drawn as a placeholder if need be) otherwise. For specific art with a
    /// generic fallback: `["crop-young-corn", "crop-young"]`.
    func firstAvailable(_ names: [String]) -> String {
        for name in names.dropLast() where !missing.contains(name) {
            if cache[name] != nil || Self.loadImage(named: name) != nil { return name }
            missing.insert(name)
        }
        return names[names.count - 1]
    }

    private static func loadImage(named name: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Art"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
