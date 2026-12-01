import FarmEngine
import SpriteKit

/// Something that walks the farm: a holder node that moves from tile to tile
/// and, inside it, the sprite that hops, bobs and turns. Keeping them apart
/// lets a step and a hop run at once without fighting over the position.
@MainActor
final class Actor {
    let node = SKNode()
    let body: SKSpriteNode

    init(texture: SKTexture, size: CGFloat) {
        body = SKSpriteNode(texture: texture, size: CGSize(width: size, height: size))
        node.addChild(body)
    }

    /// A slow breath in place, starting at a random point so a pen of
    /// animals doesn't bob in step.
    func idle(amount: CGFloat = 0.04, period: TimeInterval = 1.4) {
        let up = SKAction.scaleY(to: 1 + amount, duration: period / 2)
        let down = SKAction.scaleY(to: 1, duration: period / 2)
        up.timingMode = .easeInEaseOut
        down.timingMode = .easeInEaseOut
        body.run(.sequence([.wait(forDuration: .random(in: 0...period)), .repeatForever(.sequence([up, down]))]),
                 withKey: "idle")
    }

    /// Moves to `position`; when animated, with a small hop. Sprites drawn
    /// facing right are turned to face the way they go (`flips`).
    func step(to position: CGPoint, animated: Bool, flips: Bool = false, hop: CGFloat = 3) {
        guard node.position != position else { return }
        if flips, position.x != node.position.x {
            body.xScale = position.x < node.position.x ? -1 : 1
        }
        node.removeAction(forKey: "move")
        guard animated else {
            node.position = position
            return
        }
        let duration = 0.14
        node.run(.move(to: position, duration: duration), withKey: "move")
        let rise = SKAction.moveTo(y: hop, duration: duration / 2)
        let fall = SKAction.moveTo(y: 0, duration: duration / 2)
        rise.timingMode = .easeOut
        fall.timingMode = .easeIn
        body.run(.sequence([rise, fall]), withKey: "hop")
    }
}

/// Short effects drawn over the farm.
@MainActor
enum Effects {
    /// The tool in hand swung through a quarter turn beside the farmer, toward
    /// `facing`.
    static func swing(_ texture: SKTexture, from origin: CGPoint, facing: Direction, tileSize: CGFloat, in parent: SKNode) {
        let tool = SKSpriteNode(texture: texture, size: CGSize(width: tileSize * 0.8, height: tileSize * 0.8))
        let offset = tileSize * 0.45
        tool.position = CGPoint(x: origin.x + CGFloat(facing.dx) * offset, y: origin.y - CGFloat(facing.dy) * offset + 6)
        tool.zPosition = 6
        // Drawn with the head up and right; left swings are mirrored.
        let mirrored = facing == .left
        tool.xScale = mirrored ? -1 : 1
        let turn: CGFloat = mirrored ? .pi / 2 : -.pi / 2
        tool.zRotation = -turn / 3
        parent.addChild(tool)
        let swing = SKAction.rotate(byAngle: turn, duration: 0.12)
        swing.timingMode = .easeIn
        tool.run(.sequence([swing, .fadeOut(withDuration: 0.08), .removeFromParent()]))
    }

    /// A few square bits flying out of a tile and falling away: soil, water,
    /// leaves, stone chips or wood chips.
    static func bits(_ color: SKColor, at center: CGPoint, count: Int = 6, in parent: SKNode) {
        for _ in 0..<count {
            let bit = SKSpriteNode(color: color, size: CGSize(width: 3, height: 3))
            bit.position = CGPoint(x: center.x + .random(in: -4...4), y: center.y + .random(in: -4...4))
            bit.zPosition = 6
            parent.addChild(bit)
            let dx = CGFloat.random(in: -14...14)
            let up = SKAction.moveBy(x: dx / 2, y: .random(in: 6...12), duration: 0.12)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: dx / 2, y: -14, duration: 0.2)
            down.timingMode = .easeIn
            bit.run(.sequence([up, .group([down, .fadeOut(withDuration: 0.2)]), .removeFromParent()]))
        }
    }

    /// An item rising from a tile and drifting into the farmer's hands.
    static func pickUp(_ texture: SKTexture, from start: CGPoint, to end: CGPoint, tileSize: CGFloat, in parent: SKNode) {
        let item = SKSpriteNode(texture: texture, size: CGSize(width: tileSize * 0.75, height: tileSize * 0.75))
        item.position = start
        item.zPosition = 7
        parent.addChild(item)
        let rise = SKAction.moveBy(x: 0, y: tileSize * 0.6, duration: 0.18)
        rise.timingMode = .easeOut
        let fly = SKAction.move(to: CGPoint(x: end.x, y: end.y + tileSize * 0.4), duration: 0.22)
        fly.timingMode = .easeIn
        item.run(.sequence([rise, .group([fly, .scale(to: 0.5, duration: 0.22)]), .fadeOut(withDuration: 0.08), .removeFromParent()]))
    }

    /// A small heart floating up from a petted animal.
    static func heart(above point: CGPoint, in parent: SKNode) {
        let heart = SKLabelNode(text: "♥")
        heart.fontName = "Menlo-Bold"
        heart.fontSize = 14
        heart.fontColor = SKColor(red: 0.95, green: 0.3, blue: 0.4, alpha: 1)
        heart.position = CGPoint(x: point.x, y: point.y + 12)
        heart.zPosition = 7
        parent.addChild(heart)
        heart.run(.sequence([.group([.moveBy(x: 0, y: 16, duration: 0.6), .fadeOut(withDuration: 0.6)]), .removeFromParent()]))
    }
}
