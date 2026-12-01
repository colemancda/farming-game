import FarmEngine
import SpriteKit

/// What the farmer holds: a tool, or a kind of seeds.
enum Hand: Equatable {
    case tool(Tool)
    case seeds(Crop)
    case sprinkler
    case milkPail
    case egg
}

/// Draws a `Game` and turns the keyboard into actions.
///
/// The scene owns no rules: every key becomes an `Action` for
/// `Game.perform`, the clock runs through `Game.passTime`, and when the day
/// is over the scene calls `Game.sleep()` and shows the night's report.
/// After each change it redraws from the game's state.
///
/// Keys: arrows or WASD walk, Space uses what is in hand, E interacts,
/// 1–5 pick a tool, 6 picks seeds (again to cycle the kinds in season),
/// B buys a packet of the seeds in hand and F a portion of fodder (facing
/// the stall).
@MainActor
public final class FarmScene: SKScene {
    public static let tileSize: CGFloat = 32
    /// How much of the farm the camera shows, in tiles.
    public static let view = (columns: 18, rows: 12)

    public private(set) var game: Game
    /// Real seconds for one minute on the game's clock.
    public var secondsPerGameMinute: TimeInterval = 0.4

    private let art: ArtBook
    private let world = SKNode()
    /// Follows the farmer; the HUD and the menus ride on it.
    private let cameraNode = SKCameraNode()
    private var groundNodes: [SKSpriteNode] = []
    private var overlayNodes: [SKSpriteNode] = []
    private var groundNames: [String] = []    // name|rotation, to redraw only what changed
    private lazy var weatherLayer = WeatherLayer(size: CGSize(width: CGFloat(game.farm.width) * Self.tileSize,
                                                              height: CGFloat(game.farm.height) * Self.tileSize))
    private var walkStep = 0
    private var eggNodes: [SKSpriteNode] = []
    private let incubatorNode = SKSpriteNode()
    private var nextAnimalIdle: TimeInterval = 0
    private var overlayNames: [String?] = []
    private lazy var player = Actor(texture: art.texture("player-down"), size: Self.tileSize)
    private var animals: [Int: Actor] = [:]
    private let shade = SKSpriteNode(color: .black, size: .zero)
    private let hud: HUD
    var stallMenu: StallMenu
    lazy var rucksack = RucksackPanel(width: size.width * 0.8, art: art)
    lazy var yearPanel = YearPanel(width: size.width * 0.6)
    private var hand: Hand = .tool(.hoe)
    private var lastUpdate: TimeInterval?
    private var timeBank: TimeInterval = 0

    /// Where the game saves itself each morning; `nil` to not save.
    public var saveURL: URL? = SaveStore.url

    /// A new farm.
    public convenience init(seed: UInt64) {
        self.init(game: Game(seed: seed))
        hud.flash("A new farm. The field needs clearing: 1–5 tools, Space to use, E to interact.", seconds: 8)
    }

    /// Goes on with `game` (a saved one, usually).
    public init(game: Game) {
        self.game = game
        let art = ArtBook()
        self.art = art
        Actor.pointSize = { [art] texture, tile in art.pointSize(of: texture, tile: tile) }
        let ts = Self.tileSize
        let mapSize = CGSize(width: CGFloat(game.farm.width) * ts, height: CGFloat(game.farm.height) * ts)
        let viewWidth = CGFloat(Self.view.columns) * ts
        hud = HUD(width: viewWidth, art: art)
        stallMenu = StallMenu(width: viewWidth * 0.92)
        super.init(size: CGSize(width: viewWidth, height: CGFloat(Self.view.rows) * ts + HUD.height))
        scaleMode = .aspectFit
        anchorPoint = .zero
        backgroundColor = .black
        build(mapSize: mapSize)
        redraw()
        followCamera(immediately: true)
        hud.flash("\(game.date.text). Welcome back.", seconds: 4)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Building the nodes

    private func build(mapSize: CGSize) {
        addChild(world)
        let farm = game.farm
        for index in 0..<(farm.width * farm.height) {
            let point = Point(index % farm.width, index / farm.width)
            let ground = SKSpriteNode(texture: nil, size: CGSize(width: Self.tileSize, height: Self.tileSize))
            ground.position = scenePosition(of: point)
            ground.zPosition = 0
            world.addChild(ground)
            groundNodes.append(ground)
            groundNames.append("")

            // Things on the ground stand on the tile's bottom edge and are
            // sorted by row, so tall ones overlap the tile behind them.
            let overlay = SKSpriteNode(texture: nil, size: ground.size)
            overlay.anchorPoint = CGPoint(x: 0.5, y: 0)
            overlay.position = CGPoint(x: ground.position.x, y: ground.position.y - Self.tileSize / 2)
            overlay.zPosition = depth(row: point.y)
            world.addChild(overlay)
            overlayNodes.append(overlay)
            overlayNames.append(nil)
        }
        // The greenhouse is drawn tile by tile (its walls), since it can
        // appear after the farm is built.
        for structure in farm.structures where structure.kind != .greenhouse {
            let area = structure.area
            let node = SKSpriteNode(texture: art.texture(Self.artName(structure.kind), tiles: area.width, area.height))
            node.size = CGSize(width: CGFloat(area.width) * Self.tileSize, height: CGFloat(area.height) * Self.tileSize)
            node.anchorPoint = .zero
            node.position = CGPoint(x: CGFloat(area.x) * Self.tileSize,
                                    y: CGFloat(farm.height - area.y - area.height) * Self.tileSize)
            node.zPosition = depth(row: area.y + area.height - 1)
            world.addChild(node)
        }
        world.addChild(player.node)
        player.idle(amount: 0.03, period: 1.8)

        incubatorNode.size = CGSize(width: Self.tileSize, height: Self.tileSize)
        incubatorNode.position = scenePosition(of: Point(22, 3))
        incubatorNode.zPosition = depth(row: 3)
        incubatorNode.isHidden = true
        world.addChild(incubatorNode)

        weatherLayer.zPosition = 1000
        world.addChild(weatherLayer)

        shade.anchorPoint = .zero
        shade.size = mapSize
        shade.zPosition = 1001
        shade.alpha = 0
        world.addChild(shade)

        addChild(cameraNode)
        camera = cameraNode
        let top = size.height / 2 - HUD.height
        stallMenu.position = CGPoint(x: 0, y: top - 12)
        stallMenu.zPosition = 2030
        cameraNode.addChild(stallMenu)
        rucksack.position = CGPoint(x: 0, y: top - 24)
        rucksack.zPosition = 2030
        cameraNode.addChild(rucksack)
        yearPanel.position = CGPoint(x: 0, y: top - 50)
        yearPanel.zPosition = 2031
        cameraNode.addChild(yearPanel)

        hud.position = CGPoint(x: -size.width / 2, y: top)
        hud.zPosition = 2020
        cameraNode.addChild(hud)
    }

    /// Draw order for row `row` of the map: lower rows (nearer the bottom
    /// of the screen) in front. Actors draw just in front of their row.
    private func depth(row: Int) -> CGFloat {
        10 + CGFloat(row) * 2
    }

    /// The part of the farm the camera shows (below the HUD), in the world's
    /// coordinates.
    var visibleRect: CGRect {
        CGRect(x: cameraNode.position.x - size.width / 2, y: cameraNode.position.y - size.height / 2,
               width: size.width, height: size.height)
    }

    /// Keeps the farmer in the middle of the view, without showing past the
    /// farm's edges.
    private func followCamera(immediately: Bool) {
        let mapWidth = CGFloat(game.farm.width) * Self.tileSize
        let mapHeight = CGFloat(game.farm.height) * Self.tileSize
        let farmer = player.node.position
        func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            high < low ? (low + high) / 2 : min(max(value, low), high)
        }
        let target = CGPoint(
            x: clamp(farmer.x, size.width / 2, mapWidth - size.width / 2),
            y: clamp(farmer.y + HUD.height / 2, size.height / 2, mapHeight - size.height / 2 + HUD.height)
        )
        if immediately {
            cameraNode.position = target
        } else {
            cameraNode.position = CGPoint(x: cameraNode.position.x + (target.x - cameraNode.position.x) * 0.2,
                                          y: cameraNode.position.y + (target.y - cameraNode.position.y) * 0.2)
        }
    }

    private static func artName(_ kind: Structure.Kind) -> String {
        switch kind {
        case .house: "house"
        case .barn: "barn"
        case .shippingBin: "shipping-bin"
        case .greenhouse: "greenhouse"
        case .stall: "stall"
        }
    }

    /// The center of a tile in scene coordinates (the map's row 0 is at the
    /// top).
    private func scenePosition(of point: Point) -> CGPoint {
        CGPoint(x: (CGFloat(point.x) + 0.5) * Self.tileSize,
                y: (CGFloat(game.farm.height - point.y) - 0.5) * Self.tileSize)
    }

    // MARK: Drawing the state

    private func redraw() {
        let farm = game.farm
        for index in farm.tiles.indices {
            let point = Point(index % farm.width, index / farm.width)
            let (ground, overlay) = artNames(at: point)
            let rotation = groundRotation(at: point)
            let key = "\(ground)|\(rotation)"
            if groundNames[index] != key {
                groundNames[index] = key
                let node = groundNodes[index]
                node.texture = art.texture(ground)
                node.zRotation = rotation
                shimmer(node, ground)
            }
            if overlayNames[index] != overlay {
                overlayNames[index] = overlay
                let node = overlayNodes[index]
                node.isHidden = overlay == nil
                if let overlay {
                    let texture = art.texture(overlay)
                    node.texture = texture
                    let pixels = texture.size()
                    _ = pixels
                    node.size = art.pointSize(of: texture, tile: Self.tileSize)
                }
            }
        }
        redrawActors(animated: false)
        weatherLayer.show(game.weather)
        updateLight()
        hud.update(game: game, hand: handText, handIcon: handIcon)
    }

    private func artNames(at point: Point) -> (ground: String, overlay: String?) {
        switch game.farm.tile(at: point)! {
        case .structure(.greenhouse): ("path", "greenhouse-wall")
        case .grass, .structure: (grassName, nil)
        case .sprinkler: ("soil-dry", "sprinkler")
        case .weeds: (grassName, "weeds")
        case .stone: (grassName, "stone")
        case .stump: (grassName, "stump")
        case .fence: (grassName, art.firstAvailable([fenceArtName(at: point), "fence"]))
        case .path: ("path", nil)
        case .water:
            switch pondBanks(at: point).count {
            case 0: ("water", art.firstAvailable(["water-lily", ""]).isEmpty ? nil : "water-lily")
            case 1: (art.firstAvailable(["water-edge", "water"]), nil)
            default: (art.firstAvailable(["water-corner", "water"]), nil)
            }
        case .soil(let soil):
            (soil.isWatered ? "soil-wet" : "soil-dry", soil.planting.map(cropArtName))
        }
    }

    /// The grass of the season: golden in fall, snowy in winter.
    private var grassName: String {
        switch game.date.season {
        case .fall: art.firstAvailable(["grass-fall", "grass"])
        case .winter: art.firstAvailable(["grass-winter", "grass"])
        case .spring, .summer: "grass"
        }
    }

    /// The sides of a pond tile that touch land.
    private func pondBanks(at point: Point) -> [Direction] {
        Direction.allCases.filter { direction in
            if case .water? = game.farm.tile(at: point.moved(direction)) { return false }
            return true
        }
    }

    /// Pond edge pictures are drawn with the bank on top (corners: top and
    /// left); they are turned to face the land.
    private func groundRotation(at point: Point) -> CGFloat {
        guard case .water? = game.farm.tile(at: point) else { return 0 }
        let banks = Set(pondBanks(at: point).map { "\($0)" })
        switch banks {
        case ["up"], ["up", "left"]: return 0
        case ["left"], ["down", "left"]: return .pi / 2
        case ["down"], ["down", "right"]: return .pi
        case ["right"], ["up", "right"]: return -.pi / 2
        default: return 0
        }
    }

    /// Water and its edges swap between two frames so the pond shimmers.
    private func shimmer(_ node: SKSpriteNode, _ ground: String) {
        node.removeAction(forKey: "shimmer")
        let second = ground == "water" ? "water-2" : ground == "water-edge" ? "water-edge-2" : nil
        guard let second, art.firstAvailable([second, ""]) == second else { return }
        let frames = [art.texture(ground), art.texture(second)]
        node.run(.sequence([.wait(forDuration: .random(in: 0...0.8)),
                            .repeatForever(.animate(with: frames, timePerFrame: 0.8))]), withKey: "shimmer")
    }

    /// Crops use their own picture for a stage when there is one, the
    /// shared one otherwise (ripe crops always have their own).
    private func cropArtName(_ planting: Planting) -> String {
        let crop = planting.crop.name
        switch planting.stage {
        case .seed: return "crop-seed"
        case .sprout: return art.firstAvailable(["crop-sprout-\(crop)", "crop-sprout"])
        case .young: return art.firstAvailable(["crop-young-\(crop)", "crop-young"])
        case .ripe: return "crop-ripe-\(crop)"
        case .withered: return art.firstAvailable(["crop-withered-\(crop)", "crop-withered"])
        }
    }

    /// Fence pieces join their neighbors: rails, posts, corners and ends.
    private func fenceArtName(at point: Point) -> String {
        func isFence(_ direction: Direction) -> Bool {
            if case .fence? = game.farm.tile(at: point.moved(direction)) { return true }
            return false
        }
        let (left, right, up, down) = (isFence(.left), isFence(.right), isFence(.up), isFence(.down))
        switch (left, right, up, down) {
        case (false, true, false, true): return "fence-corner-tl"
        case (true, false, false, true): return "fence-corner-tr"
        case (false, true, true, false): return "fence-corner-bl"
        case (true, false, true, false): return "fence-corner-br"
        case (true, true, false, true): return "fence-tee-down"
        case (_, _, true, true): return "fence-v"
        case (true, true, _, _): return "fence-h"
        case (false, true, _, _): return "fence-h-start"
        case (true, false, _, _): return "fence-h-end"
        case (false, false, false, true): return "fence-v-top"
        case (false, false, true, false): return "fence-v-bottom"
        default: return "fence-h"
        }
    }

    /// Eggs on the pen's floor, and the incubator beside the barn.
    private func redrawBarnThings() {
        let eggs = game.barn.eggs
        while eggNodes.count < eggs.count {
            let node = SKSpriteNode(texture: art.texture("icon-egg"))
            node.size = CGSize(width: Self.tileSize * 0.55, height: Self.tileSize * 0.55)
            world.addChild(node)
            eggNodes.append(node)
        }
        for (index, node) in eggNodes.enumerated() {
            node.isHidden = index >= eggs.count
            if index < eggs.count {
                let center = scenePosition(of: eggs[index])
                node.position = CGPoint(x: center.x, y: center.y - Self.tileSize * 0.2)
                node.zPosition = depth(row: eggs[index].y) + 0.5
            }
        }
        if let incubator = game.barn.incubator {
            incubatorNode.isHidden = false
            incubatorNode.texture = art.texture("incubator")
            if incubator.isEmpty {
                incubatorNode.removeAction(forKey: "glow")
                incubatorNode.alpha = 1
            } else if incubatorNode.action(forKey: "glow") == nil {
                incubatorNode.run(.repeatForever(.sequence([.fadeAlpha(to: 0.7, duration: 0.7),
                                                            .fadeAlpha(to: 1, duration: 0.7)])), withKey: "glow")
            }
        } else {
            incubatorNode.isHidden = true
        }
    }

    private func redrawActors(animated: Bool) {
        redrawBarnThings()
        let facingName = Self.playerArtName(game.player.facing)
        player.rest = art.texture(facingName)
        let target = scenePosition(of: game.player.position)
        if animated, player.node.position != target {
            // Up to four walk frames: with four, each step shows two of
            // them, so two steps make a whole cycle.
            let walk = (1...4).map { "\(facingName)-walk-\($0)" }.filter { art.firstAvailable([$0, ""]) == $0 }
            if !walk.isEmpty {
                walkStep += 1
                let perStep = walk.count >= 4 ? 2 : 1
                let start = (walkStep * perStep) % walk.count
                player.play((0..<perStep).map { art.texture(walk[(start + $0) % walk.count]) }, over: Actor.stepDuration)
            }
        }
        player.node.zPosition = depth(row: game.player.position.y) + 1
        player.step(to: target, animated: animated)
        for animal in game.barn.animals {
            let actor: Actor
            if let existing = animals[animal.id] {
                actor = existing
            } else {
                actor = Actor(texture: art.texture(animal.species == .cow ? "cow" : "chicken"), size: Self.tileSize)
                actor.node.position = scenePosition(of: animal.position)
                world.addChild(actor.node)
                actor.idle(amount: animal.species == .cow ? 0.03 : 0.06, period: animal.species == .cow ? 2.2 : 1.0)
                animals[animal.id] = actor
            }
            let species = animal.species == .cow ? "cow" : "chicken"
            // Chicks and calves, and expecting cows, have their own pictures;
            // without them the young are the grown picture drawn smaller and
            // an expecting cow shows a heart.
            let young = !animal.isGrown
            let youngName = animal.species == .cow ? "calf" : "chick"
            let youngArt = art.firstAvailable([youngName, ""]) == youngName
            actor.body.setScale(young && !youngArt ? 0.65 : 1)
            let expectingArt = art.firstAvailable(["cow-expecting", ""]) == "cow-expecting"
            actor.showHeart(animal.isExpecting && !expectingArt)
            // A sick animal has its own picture if there is one, else it
            // looks grey.
            let sick = "\(species)-sick"
            let hasSickArt = art.firstAvailable([sick, ""]) == sick
            actor.rest = art.texture(
                young && youngArt ? youngName
                    : animal.isSick && hasSickArt ? sick
                    : animal.isExpecting && expectingArt ? "cow-expecting"
                    : species)
            actor.body.color = SKColor(white: 0.55, alpha: 1)
            actor.body.colorBlendFactor = animal.isSick && !hasSickArt ? 0.55 : 0
            let target = scenePosition(of: animal.position)
            if animated, !animal.isSick, !young, actor.node.position != target {
                let walk = ["\(species)-walk", "\(species)-walk-2"].filter { art.firstAvailable([$0, ""]) == $0 }
                actor.play(walk.map { art.texture($0) }, over: Actor.stepDuration * 1.4)
            }
            actor.node.zPosition = depth(row: animal.position.y) + 1
            // Kenney's animals face right: they turn to face where they go.
            actor.step(to: target, animated: animated, flips: true, hop: animal.species == .chicken ? 4 : 1.5)
        }
    }

    /// Now and then a healthy animal pecks or grazes for a moment.
    private func idleAnimal() {
        guard let animal = game.barn.animals.filter({ !$0.isSick && $0.isGrown }).randomElement(),
              let actor = animals[animal.id], !actor.isPosing else { return }
        let name = animal.species == .cow ? "cow-graze" : "chicken-peck"
        guard art.firstAvailable([name, ""]) == name else { return }
        actor.pose(art.texture(name), for: animal.species == .cow ? 1.4 : 0.5)
    }

    private static func playerArtName(_ facing: Direction) -> String {
        switch facing {
        case .up: "player-up"
        case .down: "player-down"
        case .left: "player-left"
        case .right: "player-right"
        }
    }

    /// Evening darkens the farm from 17:00 to 20:00; rain greys it.
    private func updateLight() {
        let minutes = game.clock.minutes
        var dark = 0.0
        if minutes >= 20 * 60 {
            dark = 0.5
        } else if minutes >= 17 * 60 {
            dark = 0.5 * Double(minutes - 17 * 60) / 180
        }
        if game.weather == .rainy || game.weather == .stormy { dark = max(dark, 0.2) }
        shade.alpha = CGFloat(dark)
        sound.setMusicVolume(minutes >= 20 * 60 ? 0.18 : 0.35)
    }

    // MARK: Sounds

    private let sound = SoundBoard.shared

    public override func didMove(to view: SKView) {
        sound.startMusic()
    }

    /// What an event looks like on the farm.
    private func animate(_ event: Event, tool: Tool?) {
        func bits(_ point: Point, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat, count: Int = 6) {
            Effects.bits(SKColor(red: r, green: g, blue: b, alpha: 1), at: scenePosition(of: point), count: count, in: world)
        }
        switch event {
        case .tilled(let point): bits(point, 0.45, 0.3, 0.17)
        case .watered(let point): bits(point, 0.45, 0.7, 0.95, count: 8)
        case .chopped(let point): bits(point, 0.8, 0.62, 0.38)
        case .sowed(_, let point): bits(point, 0.35, 0.25, 0.12, count: 3)
        case .cleared(let point):
            switch tool {
            case .hammer?: bits(point, 0.62, 0.62, 0.66, count: 8)   // stone chips
            case .axe?: bits(point, 0.8, 0.62, 0.38, count: 10)      // the stump splits
            case .sickle?: bits(point, 0.3, 0.6, 0.22)               // cut leaves
            default: bits(point, 0.5, 0.42, 0.22)                    // a withered crop dug in
            }
        case .harvested(let crop, let point), .harvestedFine(let crop, let point):
            let icon = art.texture(art.firstAvailable(Item.produce(crop).iconNames))
            Effects.pickUp(icon, from: scenePosition(of: point), to: scenePosition(of: game.player.position),
                           tileSize: Self.tileSize, in: world)
        case .petted(let animal):
            Effects.heart(above: scenePosition(of: animal.position), in: world)
        case .milked(let cow, _):
            Effects.pickUp(art.texture("icon-milk"), from: scenePosition(of: cow.position),
                           to: scenePosition(of: game.player.position), tileSize: Self.tileSize, in: world)
        case .pickedUpEgg(let point):
            Effects.pickUp(art.texture("icon-egg"), from: scenePosition(of: point),
                           to: scenePosition(of: game.player.position), tileSize: Self.tileSize, in: world)
        case .expecting(let cow):
            Effects.heart(above: scenePosition(of: cow.position), in: world)
        default:
            break
        }
    }

    private static func soundName(_ tool: Tool) -> String {
        switch tool {
        case .hoe: "hoe"
        case .wateringCan: "watering-can"
        case .sickle: "sickle"
        case .hammer: "hammer"
        case .axe: "axe"
        }
    }

    /// The sound an event makes, and how loud, if any. Tool swings have
    /// their own sound (see `perform`), so tilling, watering and clearing
    /// make none here.
    private static func sound(for event: Event) -> (String, Float)? {
        switch event {
        case .moved: ("step-\(Int.random(in: 1...3))", 0.25)
        case .received(.lumber, _): ("stump-falls", 0.8)
        case .sowed: ("sow", 0.6)
        case .harvested: ("harvest", 0.8)
        case .harvestedFine: ("pet", 0.8)
        case .placed: ("sow", 0.8)
        case .milked: ("refill", 0.7)
        case .pickedUpEgg: ("harvest", 0.7)
        case .incubating: ("sow", 0.7)
        case .expecting: ("new-animal", 0.7)
        case .refilledCan: ("refill", 0.7)
        case .shipped, .bought: ("coins", 0.8)
        case .fedAnimals, .collected: ("collect", 0.7)
        case .petted: ("pet", 0.6)
        case .newAnimal: ("new-animal", 0.7)
        case .passedOut: ("passed-out", 0.9)
        case .wentToBed: ("door", 0.8)
        default: nil
        }
    }

    private var handIcon: SKTexture {
        switch hand {
        case .tool(let tool): art.texture(tool.iconName)
        case .seeds(let crop): art.texture(art.firstAvailable(Item.seeds(crop).iconNames))
        case .sprinkler: art.texture(art.firstAvailable(Item.sprinkler.iconNames))
        case .milkPail: art.texture(art.firstAvailable(Item.milkPail.iconNames))
        case .egg: art.texture("icon-egg")
        }
    }

    private var handText: String {
        switch hand {
        case .tool(let tool): tool.name
        case .seeds(let crop): "\(crop.name) seeds ×\(game.player.inventory.count(of: .seeds(crop)))"
        case .sprinkler: "Sprinkler ×\(game.player.inventory.count(of: .sprinkler))"
        case .milkPail: game.player.inventory.count(of: .milkPail) > 0 ? "Milk pail" : "Milk pail (none)"
        case .egg: "Egg ×\(game.player.inventory.count(of: .egg)) (for the incubator)"
        }
    }

    // MARK: Turning input into actions

    private func perform(_ action: Action) {
        let origin = scenePosition(of: game.player.position)
        do throws(ActionError) {
            let events = try game.perform(action)
            if case .use(let tool) = action {
                let base = "\(Self.playerArtName(game.player.facing))-work"
                let work = [base, base + "-2"].filter { art.firstAvailable([$0, ""]) == $0 }
                player.play(work.map { art.texture($0) }, over: 0.26)
                sound.play(Self.soundName(tool), volume: 0.7)
                // The working frames show the farmer holding a tool; the
                // tool's picture swings beside him only when there are none.
                if work.isEmpty {
                    Effects.swing(art.texture(tool.iconName), from: origin, facing: game.player.facing,
                                  tileSize: Self.tileSize, in: world)
                }
            }
            let tool: Tool? = if case .use(let tool) = action { tool } else { nil }
            for event in events {
                animate(event, tool: tool)
                if let message = event.message { hud.flash(message) }
                if let (name, volume) = Self.sound(for: event) { sound.play(name, volume: volume) }
            }
        } catch {
            if let message = error.message {
                hud.flash(message)
                sound.play("error", volume: 0.5)
            }
        }
        if game.mustSleep { endDay() }
        redraw()
        if case .walk = action { redrawActors(animated: true) }
    }

    private func useHand() {
        switch hand {
        case .tool(let tool): perform(.use(tool))
        case .seeds(let crop): perform(.sow(crop))
        case .sprinkler: perform(.place(.sprinkler))
        case .milkPail: perform(.milk)
        case .egg: perform(.incubate)
        }
    }

    /// The seeds of the season, cycling from the current one.
    private func nextSeeds() {
        let inSeason = Crop.allCases.filter { $0.season == game.date.season }
        guard !inSeason.isEmpty else {
            hud.flash("Nothing can be sown in winter.")
            return
        }
        if case .seeds(let current) = hand, let index = inSeason.firstIndex(of: current) {
            hand = .seeds(inSeason[(index + 1) % inSeason.count])
        } else {
            hand = .seeds(inSeason[0])
        }
        hud.update(game: game, hand: handText, handIcon: handIcon)
    }

    private func endDay() {
        let report = game.sleep()
        sound.play("new-day", volume: 0.6)
        var text = report.text(waiting: game.barn.waiting)
        if let saveURL {
            do {
                try SaveStore.save(game, to: saveURL)
                text += " · saved"
            } catch {
                text += " · could not save"
            }
        }
        hud.flash(text, seconds: 6)
        if let tally = report.yearEnded {
            yearPanel.show(tally)
            sound.play("new-animal", volume: 0.7)
        }
        if case .seeds(let crop) = hand, crop.season != game.date.season { hand = .tool(.hoe) }
        run(.sequence([.fadeAlpha(to: 0.6, duration: 0.15), .fadeAlpha(to: 1, duration: 0.6)]))
    }

    public override func update(_ currentTime: TimeInterval) {
        defer { lastUpdate = currentTime }
        followCamera(immediately: false)
        guard let last = lastUpdate, !stallMenu.isOpen, !rucksack.isOpen, !yearPanel.isOpen else { return }
        timeBank += min(currentTime - last, 0.25)
        var minutes = 0
        while timeBank >= secondsPerGameMinute {
            timeBank -= secondsPerGameMinute
            minutes += 1
        }
        if currentTime >= nextAnimalIdle {
            nextAnimalIdle = currentTime + .random(in: 1.5...3.5)
            idleAnimal()
        }
        guard minutes > 0 else { return }
        for event in game.passTime(minutes: minutes) {
            if let message = event.message { hud.flash(message) }
        }
        if game.mustSleep {
            endDay()
            redraw()
        } else {
            redrawActors(animated: true)
            updateLight()
            hud.update(game: game, hand: handText, handIcon: handIcon)
        }
    }

    /// E: the stall opens its menu; anything else is the engine's
    /// `.interact`.
    private func interact() {
        if case .structure(.stall)? = game.farm.tile(at: game.player.target), !game.mustSleep {
            guard game.isStallOpen else {
                hud.flash(ActionError.stallClosed.message ?? "")
                return
            }
            stallMenu.show(game)
            sound.play("menu-move", volume: 0.5)
            return
        }
        perform(.interact)
    }

    private func moveInStall(by delta: Int) {
        stallMenu.move(by: delta)
        sound.play("menu-move", volume: 0.4)
    }

    private func closeStall() {
        stallMenu.close()
        sound.play("menu-close", volume: 0.5)
    }

    private func buySelected() {
        guard let offer = stallMenu.selectedOffer else { return }
        perform(.buy(offer))
        if game.isStallOpen { stallMenu.show(game) } else { stallMenu.close() }
    }

    #if os(macOS)
    /// Keys while the stall's menu is open.
    private func stallKey(_ event: NSEvent) {
        switch event.keyCode {
        case 126: moveInStall(by: -1)
        case 125: moveInStall(by: 1)
        case 36, 76, 49: buySelected()   // Return, Enter, Space
        case 53: closeStall()            // Escape
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": moveInStall(by: -1)
            case "s": moveInStall(by: 1)
            case "e": buySelected()
            case "q": closeStall()
            default: break
            }
        }
    }

    public override func keyDown(with event: NSEvent) {
        if yearPanel.isOpen {
            yearPanel.close()
            sound.play("menu-close", volume: 0.5)
            return
        }
        if stallMenu.isOpen {
            stallKey(event)
            return
        }
        if rucksack.isOpen {
            if event.keyCode == 53 || event.charactersIgnoringModifiers?.lowercased() == "i" {
                rucksack.close()
                sound.play("menu-close", volume: 0.5)
            }
            return
        }
        switch event.keyCode {
        case 123: perform(.walk(.left))
        case 124: perform(.walk(.right))
        case 125: perform(.walk(.down))
        case 126: perform(.walk(.up))
        case 49: useHand()
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": perform(.walk(.up))
            case "a": perform(.walk(.left))
            case "s": perform(.walk(.down))
            case "d": perform(.walk(.right))
            case "e": interact()
            case "i":
                rucksack.show(game)
                sound.play("menu-move", volume: 0.5)
            case "1": selectTool(.hoe)
            case "2": selectTool(.wateringCan)
            case "3": selectTool(.sickle)
            case "4": selectTool(.hammer)
            case "5": selectTool(.axe)
            case "6": nextSeeds()
            case "7":
                hand = .sprinkler
                hud.update(game: game, hand: handText, handIcon: handIcon)
            case "8":
                hand = .milkPail
                hud.update(game: game, hand: handText, handIcon: handIcon)
            case "9":
                hand = .egg
                hud.update(game: game, hand: handText, handIcon: handIcon)
            default: super.keyDown(with: event)
            }
        }
    }
    #endif

    private func selectTool(_ tool: Tool) {
        hand = .tool(tool)
        hud.update(game: game, hand: handText, handIcon: handIcon)
    }
}
