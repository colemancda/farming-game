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
            ?? Self.derived(name)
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
            if cache[name] != nil || Self.loadImage(named: name) != nil || Self.derived(name) != nil { return name }
            missing.insert(name)
        }
        return names[names.count - 1]
    }

    /// Pictures made from other pictures when there is no file for them:
    /// - `grass-winter`: the grass under a layer of snow (lightened);
    /// - `water-corner`: the pond edge with a second bank turned onto its
    ///   left side, so a corner has land on top and on the left.
    private static func derived(_ name: String) -> CGImage? {
        switch name {
        case "grass-winter":
            guard let grass = loadImage(named: "grass") else { return nil }
            return draw(width: grass.width, height: grass.height) { context, rect in
                context.draw(grass, in: rect)
                context.setFillColor(CGColor(red: 0.95, green: 0.97, blue: 1, alpha: 0.62))
                context.fill(rect)
            }
        case "water-corner":
            guard let edge = loadImage(named: "water-edge") else { return nil }
            return draw(width: edge.width, height: edge.height) { context, rect in
                context.draw(edge, in: rect)
                // The bank turned a quarter (top → left), kept only along
                // the left side.
                let bank = rect.width * 5 / 16
                context.clip(to: CGRect(x: 0, y: 0, width: bank, height: rect.height))
                context.translateBy(x: rect.width, y: 0)
                context.rotate(by: .pi / 2)
                context.draw(edge, in: rect)
            }
        default:
            return nil
        }
    }

    private static func draw(width: Int, height: Int, _ body: (CGContext, CGRect) -> Void) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .none
        body(context, CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    private static func loadImage(named name: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Art"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

extension FarmScene {
    /// The game's icon (`Art/app-icon.png`), for the app to show.
    public static var appIcon: CGImage? {
        guard let url = Bundle.module.url(forResource: "app-icon", withExtension: "png", subdirectory: "Art"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
