// Copies the tiles the game uses from Kenney's "Tiny Farm" and "Tiny Town"
// packs (CC0, kenney.nl) into Sources/FarmScene/Art under the game's names,
// and assembles the buildings from their tiles.
//
//   swift Scripts/import-kenney-art.swift <folder with "2D assets"> [Sources/FarmScene/Art]
//
// Both packs are 16 × 16 pixel tiles; the game shows them at 2x with sharp
// pixels.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    print("usage: swift import-kenney-art.swift <folder with \"2D assets\"> [output folder]")
    exit(2)
}
let root = URL(fileURLWithPath: arguments[1])
let output = URL(fileURLWithPath: arguments.count > 2 ? arguments[2] : "Sources/FarmScene/Art")
let tileSize = 16

enum Pack: String {
    case farm = "Tiny Farm"
    case town = "Tiny Town"
}

func tile(_ pack: Pack, _ number: Int) -> CGImage {
    let url = root.appendingPathComponent("2D assets/\(pack.rawValue)/Tiles")
        .appendingPathComponent(String(format: "tile_%04d.png", number))
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else {
        print("missing: \(url.path)")
        exit(1)
    }
    return image
}

func save(_ image: CGImage, as name: String) {
    let url = output.appendingPathComponent("\(name).png")
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        print("could not write \(url.path)")
        exit(1)
    }
}

/// Rows of tiles (top row first) drawn into one picture; `nil` leaves a
/// tile transparent.
func compose(_ rows: [[(Pack, Int)?]]) -> CGImage {
    let height = rows.count
    let width = rows[0].count
    let context = CGContext(
        data: nil, width: width * tileSize, height: height * tileSize, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.interpolationQuality = .none
    for (rowIndex, row) in rows.enumerated() {
        for (column, entry) in row.enumerated() {
            guard let (pack, number) = entry else { continue }
            let y = (height - 1 - rowIndex) * tileSize
            context.draw(tile(pack, number), in: CGRect(x: column * tileSize, y: y, width: tileSize, height: tileSize))
        }
    }
    return context.makeImage()!
}

/// Single tiles: art name → (pack, tile number).
let singles: [(String, Pack, Int)] = [
    // ground
    ("grass", .town, 0),
    ("path", .town, 25),
    ("soil-dry", .farm, 0),
    ("soil-wet", .farm, 1),
    // on the ground
    ("weeds", .farm, 80),
    ("stone", .farm, 89),
    // fences, by which neighbors they join
    ("fence-h", .town, 81),
    ("fence-h-start", .town, 80),
    ("fence-h-end", .town, 82),
    ("fence-v", .town, 59),
    ("fence-v-top", .town, 47),
    ("fence-v-bottom", .town, 71),
    ("fence-corner-tl", .town, 44),
    ("fence-corner-tr", .town, 46),
    ("fence-corner-bl", .town, 68),
    ("fence-corner-br", .town, 70),
    ("fence-tee-down", .town, 45),
    // any crop, while growing
    ("crop-seed", .farm, 52),
    ("crop-sprout", .farm, 16),
    ("crop-young", .farm, 53),
    ("crop-withered", .farm, 55),
    // crops the pack draws stage by stage
    ("crop-sprout-carrot", .farm, 4), ("crop-young-carrot", .farm, 5),
    ("crop-ripe-carrot", .farm, 6), ("crop-withered-carrot", .farm, 7),
    ("crop-sprout-turnip", .farm, 16), ("crop-young-turnip", .farm, 17),
    ("crop-ripe-turnip", .farm, 18), ("crop-withered-turnip", .farm, 19),
    ("crop-sprout-corn", .farm, 28), ("crop-young-corn", .farm, 29),
    ("crop-ripe-corn", .farm, 30), ("crop-withered-corn", .farm, 31),
    ("crop-sprout-tomato", .farm, 40), ("crop-young-tomato", .farm, 41),
    ("crop-ripe-tomato", .farm, 42), ("crop-withered-tomato", .farm, 43),
    ("crop-ripe-strawberry", .farm, 78),
    // characters
    ("player-down", .farm, 109),
    ("chicken", .farm, 122),
    ("cow", .farm, 121),
    // small buildings
    ("shipping-bin", .farm, 76),
]

let buildings: [(String, [[(Pack, Int)?]])] = [
    // 4 × 3: red tile roof; wall with the door second from the left.
    ("house", [
        [(.town, 52), (.town, 53), (.town, 53), (.town, 54)],
        [(.town, 64), (.town, 65), (.town, 65), (.town, 66)],
        [(.town, 72), (.town, 85), (.town, 84), (.town, 75)],
    ]),
    // 5 × 3: slate roof over a red plank barn with a cross-braced door.
    ("barn", [
        [(.town, 48), (.town, 49), (.town, 49), (.town, 49), (.town, 50)],
        [(.farm, 90), (.farm, 91), (.farm, 91), (.farm, 91), (.farm, 92)],
        [(.farm, 114), (.farm, 115), (.farm, 126), (.farm, 115), (.farm, 116)],
    ]),
    // 2 × 2: an awning over crates of produce.
    ("stall", [
        [(.town, 52), (.town, 54)],
        [(.farm, 11), (.farm, 47)],
    ]),
]

/// Icons for the rucksack and the HUD.
let icons: [(String, Pack, Int)] = [
    ("icon-tool-hoe", .town, 129),
    ("icon-tool-watering-can", .farm, 84),
    ("icon-tool-sickle", .farm, 88),
    ("icon-tool-hammer", .town, 115),
    ("icon-tool-axe", .farm, 87),
    ("icon-fodder", .farm, 96),
    ("icon-milk", .farm, 123),
    ("icon-egg", .farm, 125),
    ("icon-lumber", .town, 106),
    ("icon-milk-pail", .farm, 72),
    ("icon-produce-carrot", .farm, 8),
    ("icon-produce-turnip", .farm, 20),
    ("icon-produce-corn", .farm, 32),
    ("icon-produce-tomato", .farm, 44),
]

/// A picture already in the output folder (the crops drawn for the game).
func existing(_ name: String) -> CGImage? {
    let url = output.appendingPathComponent("\(name).png")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

/// A seed bag: the sack with a small picture of the crop on it.
func seedBag(showing crop: CGImage) -> CGImage {
    let context = CGContext(
        data: nil, width: tileSize, height: tileSize, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.interpolationQuality = .none
    context.draw(tile(.farm, 74), in: CGRect(x: 0, y: 0, width: tileSize, height: tileSize))
    context.draw(crop, in: CGRect(x: 4, y: 2, width: 8, height: 8))
    return context.makeImage()!
}

/// The crop on each seed bag: Kenney's harvested crop where there is one,
/// else the crop's ripe picture.
let seedBagCrops: [(String, CGImage?)] = [
    ("carrot", tile(.farm, 8)), ("turnip", tile(.farm, 20)), ("corn", tile(.farm, 32)), ("tomato", tile(.farm, 44)),
    ("strawberry", tile(.farm, 78)), ("potato", existing("crop-ripe-potato")), ("melon", existing("crop-ripe-melon")),
    ("eggplant", existing("crop-ripe-eggplant")), ("pumpkin", existing("crop-ripe-pumpkin")),
]

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for (name, pack, number) in singles { save(tile(pack, number), as: name) }
for (name, rows) in buildings { save(compose(rows), as: name) }
for (name, pack, number) in icons { save(tile(pack, number), as: name) }
var bags = 0
for (crop, image) in seedBagCrops {
    guard let image else {
        print("no picture of \(crop) yet: run shrink-art first; skipped its seed bag")
        continue
    }
    save(seedBag(showing: image), as: "icon-seeds-\(crop)")
    bags += 1
}
print("wrote \(singles.count + buildings.count + icons.count + bags) pictures to \(output.path)")
