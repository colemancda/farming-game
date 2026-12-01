// Shrinks large source pictures (ArtSource/) to the game's pixel art.
//
//   SIZE=16 swift Scripts/shrink-art.swift ArtSource Sources/FarmScene/Art preview.png name...
// Each <name>.png becomes a SIZE x SIZE sprite (16 by default; FULL=1 and
// CROP below change how the source is framed):
//   - sprites with transparency: cropped to what is opaque, fitted into a
//     15x15 box, centered, resting on the bottom;
//   - opaque images (a ground tile): the middle of the image, whole tile;
// each output pixel takes the most common color it covers (crisp edges).
// The sheet shows, for each, the source (128px) and the result (x8).
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
let inDir = a[1], outDir = a[2], sheetPath = a[3]
let names = Array(a.dropFirst(4))
let space = CGColorSpaceCreateDeviceRGB()
let info = CGImageAlphaInfo.premultipliedLast.rawValue

func load(_ path: String) -> CGImage {
    let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(s, 0, nil)!
}
func save(_ img: CGImage, _ path: String) {
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, img, nil)
    CGImageDestinationFinalize(d)
}
func rgba(_ img: CGImage) -> (CGContext, UnsafeMutablePointer<UInt8>) {
    let c = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4, space: space, bitmapInfo: info)!
    c.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    return (c, c.data!.assumingMemoryBound(to: UInt8.self))
}
/// Bounding box of pixels with alpha > 40, in CG coordinates (origin bottom-left).
func opaqueBounds(_ img: CGImage) -> CGRect? {
    let (context, p) = rgba(img)
    defer { withExtendedLifetime(context) {} }
    var minX = img.width, minY = img.height, maxX = -1, maxY = -1
    for row in 0..<img.height { for x in 0..<img.width where p[(row * img.width + x) * 4 + 3] > 40 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, row); maxY = max(maxY, row)
    } }
    guard maxX >= 0 else { return nil }
    // rows in memory are top-down; convert to bottom-up
    return CGRect(x: minX, y: img.height - 1 - maxY, width: maxX - minX + 1, height: maxY - minY + 1)
}
func hasTransparency(_ img: CGImage) -> Bool {
    let (context, p) = rgba(img)
    defer { withExtendedLifetime(context) {} }
    for i in stride(from: 3, to: img.width * img.height * 4, by: 4 * 97) where p[i] < 200 { return true }
    return false
}

let target = Int(ProcessInfo.processInfo.environment["SIZE"] ?? "16")!
/// FULL=1: the whole square, never cropped (ground tiles, pond edges,
/// weather overlays laid over the ground).
let full = ProcessInfo.processInfo.environment["FULL"] == "1"
/// INSET (with FULL): the share of the square kept, trimming a frame some
/// pictures come with (1 keeps everything).
let inset = CGFloat(Double(ProcessInfo.processInfo.environment["INSET"] ?? "1")!)
/// CROP: for opaque pictures, the share of the middle that is kept (0.5).
let middle = CGFloat(Double(ProcessInfo.processInfo.environment["CROP"] ?? "0.5")!)

/// Downscales by taking, for each output pixel, the most common color of
/// the source pixels it covers (colors grouped to 5 bits a channel), so flat
/// pixel-art colors and outlines stay crisp instead of blurring.
func modeScale(_ img: CGImage, from rect: CGRect, into box: CGRect, canvas: Int) -> CGImage {
    let (context, p) = rgba(img)
    defer { withExtendedLifetime(context) {} }
    let out = CGContext(data: nil, width: canvas, height: canvas, bitsPerComponent: 8, bytesPerRow: canvas * 4, space: space, bitmapInfo: info)!
    let q = out.data!.assumingMemoryBound(to: UInt8.self)
    let bw = Int(box.width.rounded()), bh = Int(box.height.rounded())
    let ox = Int(box.minX.rounded()), oy = Int(box.minY.rounded())
    for cy in 0..<bh {
        for cx in 0..<bw {
            // source cell, in top-down memory rows
            let sx0 = Int(rect.minX + CGFloat(cx) * rect.width / CGFloat(bw))
            let sx1 = max(sx0 + 1, Int(rect.minX + CGFloat(cx + 1) * rect.width / CGFloat(bw)))
            let topY = CGFloat(img.height) - rect.maxY
            let sy0 = Int(topY + CGFloat(bh - 1 - cy) * rect.height / CGFloat(bh))
            let sy1 = max(sy0 + 1, Int(topY + CGFloat(bh - cy) * rect.height / CGFloat(bh)))
            var counts: [UInt32: (n: Int, r: Int, g: Int, b: Int)] = [:]
            var clear = 0, total = 0
            for y in sy0..<min(sy1, img.height) {
                for x in sx0..<min(sx1, img.width) {
                    let i = (y * img.width + x) * 4
                    total += 1
                    let alpha = Int(p[i + 3])
                    if alpha < 110 { clear += 1; continue }
                    let r = Int(p[i]) * 255 / alpha, g = Int(p[i + 1]) * 255 / alpha, b = Int(p[i + 2]) * 255 / alpha
                    let key = UInt32(min(r, 255) >> 3) << 10 | UInt32(min(g, 255) >> 3) << 5 | UInt32(min(b, 255) >> 3)
                    let e = counts[key] ?? (0, 0, 0, 0)
                    counts[key] = (e.n + 1, e.r + r, e.g + g, e.b + b)
                }
            }
            guard clear * 2 < total, let best = counts.max(by: { $0.value.n < $1.value.n })?.value else { continue }
            let px = ox + cx, py = canvas - 1 - (oy + cy)
            let o = (py * canvas + px) * 4
            q[o] = UInt8(min(255, best.r / best.n)); q[o + 1] = UInt8(min(255, best.g / best.n))
            q[o + 2] = UInt8(min(255, best.b / best.n)); q[o + 3] = 255
        }
    }
    return out.makeImage()!
}

/// CHROMA=00FF00 (or FF00FF…): pictures drawn on a flat color made
/// transparent — for subjects with white in them, which background removal
/// would eat.
let chroma: (Int, Int, Int)? = ProcessInfo.processInfo.environment["CHROMA"].flatMap { hex in
    guard hex.count == 6, let v = Int(hex, radix: 16) else { return nil }
    return ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF)
}

/// Every pixel near the chroma color becomes transparent; pixels that
/// lean toward it (anti-aliased edges) are dropped too.
func keyed(_ img: CGImage) -> CGImage {
    guard let (kr, kg, kb) = chroma else { return img }
    let (context, p) = rgba(img)
    defer { withExtendedLifetime(context) {} }
    for i in 0..<(img.width * img.height) {
        let r = Int(p[i * 4]), g = Int(p[i * 4 + 1]), b = Int(p[i * 4 + 2])
        let distance = abs(r - kr) + abs(g - kg) + abs(b - kb)
        // strongly the key's hue: the key channels high, the others low
        let lean = (kr > 128 ? r : -r) + (kg > 128 ? g : -g) + (kb > 128 ? b : -b)
        if distance < 150 || lean > (kr + kg + kb) - 120 {
            p[i * 4] = 0; p[i * 4 + 1] = 0; p[i * 4 + 2] = 0; p[i * 4 + 3] = 0
        }
    }
    return context.makeImage()!
}

func pixelate(_ img: CGImage) -> CGImage {
    let n = CGFloat(target)
    if full {
        let side = CGFloat(min(img.width, img.height)) * inset
        let square = CGRect(x: (CGFloat(img.width) - side) / 2, y: (CGFloat(img.height) - side) / 2, width: side, height: side)
        return modeScale(img, from: square, into: CGRect(x: 0, y: 0, width: n, height: n), canvas: target)
    }
    if hasTransparency(img), let box = opaqueBounds(img) {
        let fit = n - 1
        let scale = fit / max(box.width, box.height)
        let w = (box.width * scale).rounded(), h = (box.height * scale).rounded()
        return modeScale(img, from: box, into: CGRect(x: ((n - w) / 2).rounded(.down), y: 0, width: w, height: h), canvas: target)
    }
    let side = CGFloat(min(img.width, img.height)) * middle
    let mid = CGRect(x: (CGFloat(img.width) - side) / 2, y: (CGFloat(img.height) - side) / 2, width: side, height: side)
    return modeScale(img, from: mid, into: CGRect(x: 0, y: 0, width: n, height: n), canvas: target)
}

let cell = 128, gap = 8
let sheet = CGContext(data: nil, width: names.count * (cell * 2 + gap * 3), height: cell + 2 * gap, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)!
sheet.setFillColor(CGColor(red: 0.45, green: 0.75, blue: 0.4, alpha: 1))
sheet.fill(CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height))
sheet.interpolationQuality = .none
for (i, name) in names.enumerated() {
    let src = keyed(load("\(inDir)/\(name).png"))
    let px = pixelate(src)
    save(px, "\(outDir)/\(name).png")
    let x = i * (cell * 2 + gap * 3) + gap
    sheet.interpolationQuality = .medium
    sheet.draw(src, in: CGRect(x: x, y: gap, width: cell, height: cell))
    sheet.interpolationQuality = .none
    sheet.draw(px, in: CGRect(x: x + cell + gap, y: gap, width: cell, height: cell))
}
save(sheet.makeImage()!, sheetPath)
