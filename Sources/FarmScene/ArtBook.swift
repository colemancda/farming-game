import CoreGraphics
import Foundation
import ImageIO
import SpriteKit

/// Finds the picture for each name: `Art/<name>.png` in the bundle if it is
/// there, otherwise a placeholder drawn in code (`Placeholder`). So the game
/// runs with no art at all, and each file dropped into `Art/` replaces its
/// placeholder.
///
/// How big a picture is in the game is separate from how many pixels it
/// has: `Art/scale.json` says, for a name prefix, how many pixels make one
/// tile (`{"player": 256}`). A listed picture is drawn at its pixels ÷ that
/// many tiles; an unlisted one is one tile wide. Pixel art (few pixels a
/// tile) keeps sharp pixels; detailed pictures are scaled smoothly.
@MainActor
final class ArtBook {
    private var cache: [String: SKTexture] = [:]
    private var missing: Set<String> = []
    private var sheets: [String: SKTexture?] = [:]
    /// Pixels a tile, for textures whose names are listed in `scale.json`.
    private var density: [ObjectIdentifier: CGFloat] = [:]

    /// Name prefix → pixels a tile, from `Art/scale.json`.
    private static let scales: [String: Double] = {
        guard let url = Bundle.module.url(forResource: "scale", withExtension: "json", subdirectory: "Art"),
              let data = try? Data(contentsOf: url),
              let scales = try? JSONDecoder().decode([String: Double].self, from: data)
        else { return [:] }
        return scales
    }()

    /// Pixels a tile for `name`: its longest matching prefix in
    /// `scale.json`, if any.
    static func pixelsPerTile(_ name: String) -> CGFloat? {
        var best: (String, Double)?
        for (prefix, value) in scales where name.hasPrefix(prefix) && prefix.count > (best?.0.count ?? -1) {
            best = (prefix, value)
        }
        return best.map { CGFloat($0.1) }
    }

    /// Sharp pixels for pixel art; smooth, mipmapped scaling for detailed
    /// pictures (more than 64 pixels a tile).
    private func prepare(_ texture: SKTexture, named name: String) {
        if let perTile = Self.pixelsPerTile(name) {
            density[ObjectIdentifier(texture)] = perTile
            if perTile > 64 {
                texture.filteringMode = .linear
                texture.usesMipmaps = true
                return
            }
        }
        texture.filteringMode = .nearest
    }

    /// The size, in points, to draw `texture` at, for tiles of `tile`
    /// points.
    func pointSize(of texture: SKTexture, tile: CGFloat) -> CGSize {
        let pixels = texture.size()
        if let perTile = density[ObjectIdentifier(texture)] {
            return CGSize(width: pixels.width / perTile * tile, height: pixels.height / perTile * tile)
        }
        return CGSize(width: tile, height: pixels.width > 0 ? tile * pixels.height / pixels.width : tile)
    }

    /// The whole picture of `sheet`, loaded once; `nil` if it isn't in `Art/`.
    fileprivate func sheetTexture(_ sheet: SpriteSheet) -> SKTexture? {
        if let loaded = sheets[sheet.file] { return loaded }
        let texture = Self.loadImage(named: sheet.file).map { image -> SKTexture in
            let texture = SKTexture(cgImage: image)
            texture.filteringMode = .nearest
            return texture
        }
        sheets[sheet.file] = texture
        return texture
    }

    /// `size` is in tiles; it only matters for placeholders of big things
    /// (buildings).
    func texture(_ name: String, tiles width: Int = 1, _ height: Int = 1) -> SKTexture {
        if let texture = cache[name] { return texture }
        if let texture = sheetFrame(name) {
            prepare(texture, named: name)
            cache[name] = texture
            return texture
        }
        let image = Self.loadImage(named: name)
            ?? Self.derived(name)
            ?? Placeholder.image(name, width: width * 32, height: height * 32)
        let texture = SKTexture(cgImage: image)
        prepare(texture, named: name)
        cache[name] = texture
        return texture
    }

    /// The first of `names` that has a picture in `Art/`; the last one
    /// (drawn as a placeholder if need be) otherwise. For specific art with a
    /// generic fallback: `["crop-young-corn", "crop-young"]`.
    func firstAvailable(_ names: [String]) -> String {
        for name in names.dropLast() where !missing.contains(name) {
            if cache[name] != nil || sheetFrame(name) != nil || Self.loadImage(named: name) != nil
                || Self.derived(name) != nil { return name }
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

/// A sprite sheet: one picture holding many frames on a grid (rows top to
/// bottom, columns left to right), each frame known by the name a single
/// picture would have. When `Art/<file>.png` exists its frames are used;
/// otherwise single pictures with those names are (if any).
struct SpriteSheet {
    let file: String
    let columns: Int
    let rows: Int
    /// Frame name → (column, row).
    let frames: [String: (Int, Int)]

    /// The farmer, 7 columns × 4 rows: a row per direction (down, left,
    /// right, up); standing, four walk frames, two working frames.
    static let farmer: SpriteSheet = {
        var frames: [String: (Int, Int)] = [:]
        for (row, direction) in ["down", "left", "right", "up"].enumerated() {
            frames["player-\(direction)"] = (0, row)
            for step in 1...4 { frames["player-\(direction)-walk-\(step)"] = (step, row) }
            frames["player-\(direction)-work"] = (5, row)
            frames["player-\(direction)-work-2"] = (6, row)
        }
        return SpriteSheet(file: "sheet-farmer", columns: 7, rows: 4, frames: frames)
    }()

    /// The hen, facing right (left is the mirror), 6 columns: standing, two
    /// walk frames, pecking, sick, and the chick.
    static let chicken = SpriteSheet(file: "sheet-chicken", columns: 6, rows: 1, frames: [
        "chicken": (0, 0), "chicken-walk": (1, 0), "chicken-walk-2": (2, 0),
        "chicken-peck": (3, 0), "chicken-sick": (4, 0), "chick": (5, 0),
    ])

    /// The cow, facing right, 7 columns: standing, two walk frames, grazing,
    /// sick, the calf, and expecting.
    static let cow = SpriteSheet(file: "sheet-cow", columns: 7, rows: 1, frames: [
        "cow": (0, 0), "cow-walk": (1, 0), "cow-walk-2": (2, 0), "cow-graze": (3, 0),
        "cow-sick": (4, 0), "calf": (5, 0), "cow-expecting": (6, 0),
    ])

    static let all = [farmer, chicken, cow]
}

extension ArtBook {
    /// The frame `name` from a sprite sheet that is in `Art/`, if any.
    fileprivate func sheetFrame(_ name: String) -> SKTexture? {
        for sheet in SpriteSheet.all {
            guard let (column, row) = sheet.frames[name], let whole = sheetTexture(sheet) else { continue }
            let width = 1 / CGFloat(sheet.columns)
            let height = 1 / CGFloat(sheet.rows)
            // Texture coordinates start at the bottom left; rows are counted
            // from the top.
            let rect = CGRect(x: CGFloat(column) * width, y: 1 - CGFloat(row + 1) * height, width: width, height: height)
            let frame = SKTexture(rect: rect, in: whole)
            frame.filteringMode = .nearest
            return frame
        }
        return nil
    }
}
