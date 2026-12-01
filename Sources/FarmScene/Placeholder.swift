import CoreGraphics

/// Simple shapes standing in for the art, drawn with Core Graphics so they
/// work on every platform. Coordinates have their origin at the bottom left.
enum Placeholder {
    static func image(_ name: String, width: Int, height: Int) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let w = CGFloat(width)
        let h = CGFloat(height)
        draw(name, in: context, w: w, h: h)
        return context.makeImage()!
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        CGColor(red: r, green: g, blue: b, alpha: a)
    }

    private static func fill(_ c: CGContext, _ color: CGColor, _ rect: CGRect) {
        c.setFillColor(color)
        c.fill(rect)
    }

    private static func oval(_ c: CGContext, _ color: CGColor, _ rect: CGRect) {
        c.setFillColor(color)
        c.fillEllipse(in: rect)
    }

    private static func cropColor(_ name: String) -> CGColor {
        switch name {
        case "turnip": rgb(0.95, 0.9, 0.95)
        case "potato": rgb(0.78, 0.62, 0.4)
        case "strawberry", "tomato": rgb(0.9, 0.15, 0.15)
        case "corn": rgb(0.98, 0.85, 0.2)
        case "melon": rgb(0.6, 0.85, 0.4)
        case "carrot", "pumpkin": rgb(0.98, 0.55, 0.1)
        case "eggplant": rgb(0.45, 0.2, 0.55)
        default: rgb(1, 0, 1)
        }
    }

    private static func draw(_ name: String, in c: CGContext, w: CGFloat, h: CGFloat) {
        let all = CGRect(x: 0, y: 0, width: w, height: h)
        let leaf = rgb(0.25, 0.6, 0.2)
        switch name {
        case "grass":
            fill(c, rgb(0.42, 0.68, 0.32), all)
            for (x, y) in [(5, 7), (20, 4), (12, 22), (26, 17), (8, 27)] {
                fill(c, rgb(0.36, 0.6, 0.27), CGRect(x: x, y: y, width: 2, height: 3))
            }
        case "path":
            fill(c, rgb(0.82, 0.72, 0.52), all)
            for (x, y) in [(6, 9), (22, 20), (14, 3)] {
                fill(c, rgb(0.72, 0.62, 0.44), CGRect(x: x, y: y, width: 3, height: 2))
            }
        case "water":
            fill(c, rgb(0.25, 0.5, 0.85), all)
            for y in [8, 20] {
                fill(c, rgb(0.5, 0.72, 0.95), CGRect(x: 6, y: y, width: 12, height: 2))
            }
        case "soil-dry", "soil-wet":
            let wet = name == "soil-wet"
            fill(c, wet ? rgb(0.36, 0.24, 0.14) : rgb(0.6, 0.42, 0.25), all)
            for y in stride(from: 4, to: Int(h), by: 8) {
                fill(c, wet ? rgb(0.28, 0.18, 0.1) : rgb(0.5, 0.34, 0.2), CGRect(x: 2, y: y, width: Int(w) - 4, height: 2))
            }
        case "weeds":
            c.setFillColor(rgb(0.2, 0.5, 0.15))
            for x in [6, 13, 20] {
                c.move(to: CGPoint(x: x, y: 6))
                c.addLine(to: CGPoint(x: x + 3, y: 24))
                c.addLine(to: CGPoint(x: x + 6, y: 6))
                c.fillPath()
            }
        case "stone":
            oval(c, rgb(0.45, 0.45, 0.48), CGRect(x: 5, y: 6, width: 22, height: 17))
            oval(c, rgb(0.62, 0.62, 0.66), CGRect(x: 9, y: 13, width: 10, height: 7))
        case "stump":
            oval(c, rgb(0.45, 0.28, 0.14), CGRect(x: 5, y: 5, width: 22, height: 22))
            oval(c, rgb(0.72, 0.55, 0.32), CGRect(x: 9, y: 9, width: 14, height: 14))
            oval(c, rgb(0.55, 0.38, 0.2), CGRect(x: 13, y: 13, width: 6, height: 6))
        case "fence":
            fill(c, rgb(0.55, 0.36, 0.18), CGRect(x: 0, y: 18, width: w, height: 3))
            fill(c, rgb(0.55, 0.36, 0.18), CGRect(x: 0, y: 9, width: w, height: 3))
            fill(c, rgb(0.42, 0.26, 0.12), CGRect(x: 13, y: 2, width: 6, height: 26))
        case "crop-seed":
            for x in [9, 15, 21] { oval(c, rgb(0.3, 0.2, 0.1), CGRect(x: x, y: 14, width: 3, height: 3)) }
        case "crop-sprout":
            fill(c, leaf, CGRect(x: 15, y: 8, width: 2, height: 8))
            oval(c, leaf, CGRect(x: 9, y: 14, width: 7, height: 5))
            oval(c, leaf, CGRect(x: 16, y: 14, width: 7, height: 5))
        case "crop-young":
            fill(c, leaf, CGRect(x: 15, y: 5, width: 2, height: 14))
            oval(c, leaf, CGRect(x: 6, y: 12, width: 10, height: 7))
            oval(c, leaf, CGRect(x: 16, y: 12, width: 10, height: 7))
            oval(c, leaf, CGRect(x: 11, y: 18, width: 10, height: 8))
        case "crop-withered":
            let brown = rgb(0.5, 0.38, 0.2)
            fill(c, brown, CGRect(x: 15, y: 5, width: 2, height: 12))
            oval(c, brown, CGRect(x: 7, y: 9, width: 9, height: 5))
            oval(c, brown, CGRect(x: 16, y: 11, width: 9, height: 5))
        case let ripe where ripe.hasPrefix("crop-ripe-"):
            let crop = String(ripe.dropFirst("crop-ripe-".count))
            oval(c, leaf, CGRect(x: 5, y: 14, width: 10, height: 7))
            oval(c, leaf, CGRect(x: 17, y: 14, width: 10, height: 7))
            oval(c, cropColor(crop), CGRect(x: 8, y: 3, width: 16, height: 14))
        case let player where player.hasPrefix("player-"):
            oval(c, rgb(0, 0, 0, 0.25), CGRect(x: 7, y: 1, width: 18, height: 5))
            fill(c, rgb(0.2, 0.35, 0.7), CGRect(x: 9, y: 3, width: 14, height: 14))
            oval(c, rgb(0.96, 0.8, 0.65), CGRect(x: 8, y: 14, width: 16, height: 15))
            fill(c, rgb(0.85, 0.65, 0.2), CGRect(x: 7, y: 25, width: 18, height: 4))
            let (ex, ey): (CGFloat, CGFloat) =
                switch player {
                case "player-up": (0, 4)
                case "player-left": (-4, 0)
                case "player-right": (4, 0)
                default: (0, -2)
                }
            if player != "player-up" {
                oval(c, rgb(0.15, 0.1, 0.1), CGRect(x: 12 + ex, y: 19 + ey, width: 3, height: 3))
                oval(c, rgb(0.15, 0.1, 0.1), CGRect(x: 17 + ex, y: 19 + ey, width: 3, height: 3))
            }
        case "chicken":
            oval(c, rgb(0.98, 0.98, 0.95), CGRect(x: 7, y: 5, width: 18, height: 15))
            oval(c, rgb(0.98, 0.98, 0.95), CGRect(x: 16, y: 15, width: 10, height: 10))
            fill(c, rgb(0.9, 0.2, 0.2), CGRect(x: 19, y: 24, width: 4, height: 4))
            fill(c, rgb(0.95, 0.7, 0.1), CGRect(x: 25, y: 18, width: 4, height: 2))
        case "cow":
            fill(c, rgb(0.97, 0.97, 0.95), CGRect(x: 3, y: 9, width: 22, height: 14))
            fill(c, rgb(0.15, 0.15, 0.15), CGRect(x: 7, y: 14, width: 6, height: 6))
            fill(c, rgb(0.15, 0.15, 0.15), CGRect(x: 16, y: 11, width: 5, height: 5))
            fill(c, rgb(0.97, 0.97, 0.95), CGRect(x: 22, y: 15, width: 8, height: 9))
            fill(c, rgb(0.95, 0.7, 0.7), CGRect(x: 26, y: 15, width: 4, height: 4))
            for x in [5, 10, 17, 22] { fill(c, rgb(0.3, 0.3, 0.3), CGRect(x: x, y: 3, width: 3, height: 6)) }
        case "house":
            fill(c, rgb(0.92, 0.85, 0.7), CGRect(x: 6, y: 0, width: w - 12, height: h * 0.55))
            c.setFillColor(rgb(0.75, 0.25, 0.2))
            c.move(to: CGPoint(x: 0, y: h * 0.5))
            c.addLine(to: CGPoint(x: w / 2, y: h))
            c.addLine(to: CGPoint(x: w, y: h * 0.5))
            c.fillPath()
            fill(c, rgb(0.45, 0.28, 0.14), CGRect(x: w * 0.3, y: 0, width: w * 0.16, height: h * 0.35))
            fill(c, rgb(0.6, 0.8, 0.95), CGRect(x: w * 0.6, y: h * 0.2, width: w * 0.18, height: h * 0.18))
        case "barn":
            fill(c, rgb(0.65, 0.18, 0.15), CGRect(x: 4, y: 0, width: w - 8, height: h * 0.6))
            c.setFillColor(rgb(0.4, 0.4, 0.42))
            c.move(to: CGPoint(x: 0, y: h * 0.55))
            c.addLine(to: CGPoint(x: w / 2, y: h))
            c.addLine(to: CGPoint(x: w, y: h * 0.55))
            c.fillPath()
            fill(c, rgb(0.95, 0.92, 0.85), CGRect(x: w * 0.4, y: 0, width: w * 0.2, height: h * 0.45))
        case "shipping-bin":
            fill(c, rgb(0.55, 0.36, 0.18), CGRect(x: 2, y: 2, width: w - 4, height: h - 8))
            fill(c, rgb(0.7, 0.5, 0.28), CGRect(x: 0, y: h - 9, width: w, height: 5))
        case "stall":
            fill(c, rgb(0.6, 0.42, 0.25), CGRect(x: 4, y: 0, width: w - 8, height: h * 0.5))
            for i in 0..<8 {
                let color = i % 2 == 0 ? rgb(0.9, 0.3, 0.3) : rgb(0.98, 0.95, 0.9)
                fill(c, color, CGRect(x: CGFloat(i) * w / 8, y: h * 0.55, width: w / 8, height: h * 0.4))
            }
        case "sprinkler":
            oval(c, rgb(0, 0, 0, 0.25), CGRect(x: 8, y: 4, width: 16, height: 6))
            fill(c, rgb(0.55, 0.58, 0.62), CGRect(x: 14, y: 7, width: 4, height: 12))
            oval(c, rgb(0.7, 0.74, 0.78), CGRect(x: 9, y: 16, width: 14, height: 8))
            oval(c, rgb(0.35, 0.55, 0.85), CGRect(x: 13, y: 19, width: 6, height: 3))
            for (x, y) in [(5, 24), (26, 24), (8, 28), (23, 28), (16, 29)] {
                fill(c, rgb(0.5, 0.75, 1), CGRect(x: x, y: y, width: 2, height: 2))
            }
        case "greenhouse-wall":
            fill(c, rgb(0.62, 0.8, 0.85, 0.85), all)
            fill(c, rgb(0.85, 0.95, 0.97, 0.9), CGRect(x: 4, y: 18, width: 8, height: 8))
            c.setFillColor(rgb(0.93, 0.94, 0.92))
            c.fill(CGRect(x: 0, y: 0, width: w, height: 2))
            c.fill(CGRect(x: 0, y: h - 2, width: w, height: 2))
            c.fill(CGRect(x: 0, y: 0, width: 2, height: h))
            c.fill(CGRect(x: w - 2, y: 0, width: 2, height: h))
            c.fill(CGRect(x: w / 2 - 1, y: 0, width: 2, height: h))
            c.fill(CGRect(x: 0, y: h / 2 - 1, width: w, height: 2))
        default:
            fill(c, rgb(1, 0, 1), all)
        }
    }
}
