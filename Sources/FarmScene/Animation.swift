import FarmEngine
import SpriteKit

/// Something that walks the farm: a holder node that moves from tile to tile
/// and, inside it, the sprite that hops, bobs and turns. Keeping them apart
/// lets a step and a hop run at once without fighting over the position.
///
/// The holder sits at the middle of its tile; the sprite stands on the
/// tile's bottom edge, one tile wide and as tall as its picture says — so
/// a 32 × 64 sprite is two tiles tall and overlaps the tile behind it.
@MainActor
final class Actor {
    let node = SKNode()
    let body: SKSpriteNode
    private let tile: CGFloat
    /// Sizes a picture in points (the scene's `ArtBook.pointSize`); by
    /// default, one tile wide at its own proportions.
    static var pointSize: (SKTexture, CGFloat) -> CGSize = { texture, tile in
        let pixels = texture.size()
        return CGSize(width: tile, height: pixels.width > 0 ? tile * pixels.height / pixels.width : tile)
    }
    /// Where the feet are, in the holder's coordinates.
    private var ground: CGFloat { -tile / 2 }

    /// The picture between poses (standing, facing some way; sick).
    var rest: SKTexture {
        didSet { if !isPosing { show(rest) } }
    }

    init(texture: SKTexture, size: CGFloat) {
        tile = size
        body = SKSpriteNode(texture: texture)
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        rest = texture
        node.addChild(body)
        body.position = CGPoint(x: 0, y: -size / 2)
        show(texture)
    }

    /// Shows a picture at its size in the game (see `ArtBook.pointSize`).
    private func show(_ texture: SKTexture) {
        body.texture = texture
        body.size = Actor.pointSize(texture, tile)
    }

    /// Shows `texture` for `duration` (a swing, a peck), then the rest
    /// picture again.
    func pose(_ texture: SKTexture, for duration: TimeInterval) {
        play([texture], over: duration)
    }

    /// Plays `frames` evenly over `duration` (a walk cycle), then the rest
    /// picture again.
    func play(_ frames: [SKTexture], over duration: TimeInterval) {
        guard !frames.isEmpty else { return }
        body.removeAction(forKey: "pose")
        var steps: [SKAction] = []
        let each = duration / Double(frames.count)
        for frame in frames {
            steps.append(.run { [weak self] in self?.show(frame) })
            steps.append(.wait(forDuration: each))
        }
        steps.append(.run { [weak self] in
            guard let self else { return }
            self.show(self.rest)
        })
        body.run(.sequence(steps), withKey: "pose")
    }

    var isPosing: Bool { body.action(forKey: "pose") != nil }

    private var heart: SKLabelNode?

    /// A small heart floating above (an expecting cow).
    func showHeart(_ shown: Bool) {
        if shown, heart == nil {
            let heart = SKLabelNode(text: "♥")
            heart.fontName = "Menlo-Bold"
            heart.fontSize = 11
            heart.fontColor = SKColor(red: 0.95, green: 0.35, blue: 0.5, alpha: 1)
            heart.position = CGPoint(x: 0, y: ground + body.size.height + 1)
            heart.run(.repeatForever(.sequence([.moveBy(x: 0, y: 2, duration: 0.6), .moveBy(x: 0, y: -2, duration: 0.6)])))
            node.addChild(heart)
            self.heart = heart
        }
        heart?.isHidden = !shown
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
        node.run(.move(to: position, duration: Actor.stepDuration), withKey: "move")
        let rise = SKAction.moveTo(y: ground + hop, duration: Actor.stepDuration / 2)
        let fall = SKAction.moveTo(y: ground, duration: Actor.stepDuration / 2)
        rise.timingMode = .easeOut
        fall.timingMode = .easeIn
        body.run(.sequence([rise, fall]), withKey: "hop")
    }

    /// How long a step from one tile to the next takes.
    static let stepDuration: TimeInterval = 0.16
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
        tool.zPosition = 600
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
            bit.zPosition = 600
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
        item.zPosition = 700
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
        heart.zPosition = 700
        parent.addChild(heart)
        heart.run(.sequence([.group([.moveBy(x: 0, y: 16, duration: 0.6), .fadeOut(withDuration: 0.6)]), .removeFromParent()]))
    }
}

/// Rain or snow falling over the farm, and lightning in a storm.
@MainActor
final class WeatherLayer: SKNode {
    private var shown: Weather?
    private var emitter: SKEmitterNode?
    private let size: CGSize

    init(size: CGSize) {
        self.size = size
        super.init()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    private static func dot(width: Int, height: Int) -> SKTexture {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let texture = SKTexture(cgImage: context.makeImage()!)
        texture.filteringMode = .nearest
        return texture
    }

    /// Starts the weather's particles (and stops the last ones).
    func show(_ weather: Weather) {
        guard weather != shown else { return }
        shown = weather
        emitter?.removeFromParent()
        emitter = nil
        removeAction(forKey: "lightning")
        let emitter = SKEmitterNode()
        emitter.position = CGPoint(x: size.width / 2, y: size.height + 8)
        emitter.particlePositionRange = CGVector(dx: size.width * 1.2, dy: 0)
        emitter.particleColorBlendFactor = 1
        switch weather {
        case .sunny:
            return
        case .rainy, .stormy:
            emitter.particleTexture = Self.dot(width: 2, height: 9)
            emitter.particleBirthRate = weather == .stormy ? 260 : 130
            emitter.particleLifetime = 1.6
            emitter.particleSpeed = weather == .stormy ? 520 : 420
            emitter.emissionAngle = -.pi / 2 - 0.25
            emitter.particleRotation = -0.25
            emitter.particleColor = SKColor(red: 0.7, green: 0.82, blue: 1, alpha: 1)
            emitter.particleAlpha = 0.55
        case .snowy:
            emitter.particleTexture = Self.dot(width: 4, height: 4)
            emitter.particleBirthRate = 35
            emitter.particleLifetime = 14
            emitter.particleSpeed = 38
            emitter.particleSpeedRange = 14
            emitter.emissionAngle = -.pi / 2
            emitter.emissionAngleRange = 0.5
            emitter.particleScaleRange = 0.5
            emitter.particleColor = .white
            emitter.particleAlpha = 0.9
        }
        addChild(emitter)
        emitter.advanceSimulationTime(weather == .snowy ? 12 : 2)
        self.emitter = emitter
        if weather == .stormy { lightning() }
    }

    /// A white flash every few seconds.
    private func lightning() {
        let flash = SKSpriteNode(color: .white, size: size)
        flash.anchorPoint = .zero
        flash.alpha = 0
        flash.zPosition = 1
        addChild(flash)
        let strike = SKAction.sequence([
            .wait(forDuration: 5, withRange: 6),
            .fadeAlpha(to: 0.55, duration: 0.04), .fadeAlpha(to: 0, duration: 0.08),
            .fadeAlpha(to: 0.4, duration: 0.04), .fadeAlpha(to: 0, duration: 0.25),
        ])
        flash.run(.repeatForever(strike), withKey: "lightning")
    }
}
