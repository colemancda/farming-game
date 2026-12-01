// Puts a detailed character picture into a standard sprite frame, so every
// frame of a character lines up: the flat background color made
// transparent, the character trimmed, scaled smoothly to a set height and
// placed feet-down in the middle of the frame.
//
//   swift Scripts/frame-sprite.swift <in.png> <out.png> [options]
//     --canvas 512x512   the frame, in pixels
//     --height 480       the character's height in it
//     --chroma 00FF00    the flat background color to remove
//     --flip             mirror left to right (a right view → a left view)
//     --largest          keep only the largest connected shape (drops
//                        stray bits of a neighboring pose)
//     --source-height N  scale so N source pixels become --height (the same
//                        N for every frame of a row keeps the body one size,
//                        even when a raised tool makes a frame taller)
//     --keep-center      center on the input's middle, not on the trimmed
//                        shape (a swing doesn't shift the body sideways)
//
// How big the frame is in the game is set by Art/scale.json (pixels a
// tile), not here.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

var arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 2 else {
    print("usage: swift frame-sprite.swift <in.png> <out.png> [--canvas WxH] [--height H] [--chroma RRGGBB] [--flip]")
    exit(2)
}
let input = arguments.removeFirst()
let output = arguments.removeFirst()
var canvas = (width: 512, height: 512)
var targetHeight = 480
var chroma = (r: 0, g: 255, b: 0)
var flip = false
var largest = false
var sourceHeight: Int?
var keepCenter = false
while !arguments.isEmpty {
    let option = arguments.removeFirst()
    switch option {
    case "--canvas":
        let parts = arguments.removeFirst().split(separator: "x").compactMap { Int($0) }
        canvas = (parts[0], parts[1])
    case "--height":
        targetHeight = Int(arguments.removeFirst())!
    case "--chroma":
        let value = Int(arguments.removeFirst(), radix: 16)!
        chroma = ((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)
    case "--flip":
        flip = true
    case "--largest":
        largest = true
    case "--source-height":
        sourceHeight = Int(arguments.removeFirst())!
    case "--keep-center":
        keepCenter = true
    default:
        print("unknown option \(option)")
        exit(2)
    }
}

let space = CGColorSpaceCreateDeviceRGB()
let info = CGImageAlphaInfo.premultipliedLast.rawValue
guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: input) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
else {
    print("cannot read \(input)")
    exit(1)
}

// 1. The background color, and edge pixels leaning toward it, made clear.
let width = image.width, height = image.height
let keyed = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                      space: space, bitmapInfo: info)!
keyed.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
let pixels = keyed.data!.assumingMemoryBound(to: UInt8.self)
var solid = [Bool](repeating: false, count: width * height)
for row in 0..<height {
    for x in 0..<width {
        let i = (row * width + x) * 4
        let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2])
        let distance = abs(r - chroma.r) + abs(g - chroma.g) + abs(b - chroma.b)
        let lean = (chroma.r > 128 ? r : -r) + (chroma.g > 128 ? g : -g) + (chroma.b > 128 ? b : -b)
        if distance < 150 || lean > (chroma.r + chroma.g + chroma.b) - 120 || pixels[i + 3] < 40 {
            pixels[i] = 0; pixels[i + 1] = 0; pixels[i + 2] = 0; pixels[i + 3] = 0
        } else {
            solid[row * width + x] = true
        }
    }
}
// Only the largest connected shape, if asked: stray bits go.
if largest {
    var label = [Int](repeating: 0, count: width * height)
    var sizes: [Int] = [0]
    for start in 0..<(width * height) where solid[start] && label[start] == 0 {
        let id = sizes.count
        var size = 0
        var stack = [start]
        label[start] = id
        while let index = stack.popLast() {
            size += 1
            let x = index % width, y = index / width
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
            where nx >= 0 && nx < width && ny >= 0 && ny < height {
                let n = ny * width + nx
                if solid[n] && label[n] == 0 {
                    label[n] = id
                    stack.append(n)
                }
            }
        }
        sizes.append(size)
    }
    let keep = sizes.indices.dropFirst().max { sizes[$0] < sizes[$1] } ?? 0
    for index in 0..<(width * height) where solid[index] && label[index] != keep {
        solid[index] = false
        for k in 0..<4 { pixels[index * 4 + k] = 0 }
    }
}
var minX = width, minY = height, maxX = -1, maxY = -1
for index in 0..<(width * height) where solid[index] {
    let x = index % width, row = index / width
    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, row); maxY = max(maxY, row)
}
guard maxX >= 0 else {
    print("nothing left after removing the background")
    exit(1)
}

// 2. Trimmed to the character (rows in memory run top-down). With
//    --keep-center the horizontal trim is symmetric about the input's middle.
if keepCenter {
    let half = max(width / 2 - minX, maxX - width / 2)
    minX = max(0, width / 2 - half)
    maxX = min(width - 1, width / 2 + half)
}
let trimmed = keyed.makeImage()!.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))!

// 3. Scaled (to the set height, or by --source-height), feet on the frame's
//    bottom, centered.
let scale = CGFloat(targetHeight) / CGFloat(sourceHeight ?? trimmed.height)
let drawn = CGSize(width: CGFloat(trimmed.width) * scale, height: CGFloat(trimmed.height) * scale)
let frame = CGContext(data: nil, width: canvas.width, height: canvas.height, bitsPerComponent: 8,
                      bytesPerRow: 0, space: space, bitmapInfo: info)!
frame.interpolationQuality = .high
if flip {
    frame.translateBy(x: CGFloat(canvas.width), y: 0)
    frame.scaleBy(x: -1, y: 1)
}
frame.draw(trimmed, in: CGRect(x: (CGFloat(canvas.width) - drawn.width) / 2, y: 0,
                               width: drawn.width, height: drawn.height))

let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, frame.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else {
    print("cannot write \(output)")
    exit(1)
}
print("\(output): source \(trimmed.width)×\(trimmed.height) → \(Int(drawn.width))×\(Int(drawn.height)) in \(canvas.width)×\(canvas.height)")
