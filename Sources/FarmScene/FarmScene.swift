import FarmEngine
import SpriteKit

/// What the farmer holds: a tool, or a kind of seeds.
enum Hand: Equatable {
    case tool(Tool)
    case seeds(Crop)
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

    public private(set) var game: Game
    /// Real seconds for one minute on the game's clock.
    public var secondsPerGameMinute: TimeInterval = 0.4

    private let art = ArtBook()
    private let world = SKNode()
    private var groundNodes: [SKSpriteNode] = []
    private var overlayNodes: [SKSpriteNode] = []
    private var groundNames: [String] = []
    private var overlayNames: [String?] = []
    private lazy var player = Actor(texture: art.texture("player-down"), size: Self.tileSize)
    private var animals: [Int: Actor] = [:]
    private let shade = SKSpriteNode(color: .black, size: .zero)
    private let hud: HUD
    var stallMenu: StallMenu
    lazy var rucksack = RucksackPanel(width: size.width * 0.8, art: art)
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
        let ts = Self.tileSize
        let mapSize = CGSize(width: CGFloat(game.farm.width) * ts, height: CGFloat(game.farm.height) * ts)
        hud = HUD(width: mapSize.width)
        stallMenu = StallMenu(width: mapSize.width * 0.8)
        super.init(size: CGSize(width: mapSize.width, height: mapSize.height + HUD.height))
        scaleMode = .aspectFit
        anchorPoint = .zero
        backgroundColor = .black
        build(mapSize: mapSize)
        redraw()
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

            let overlay = SKSpriteNode(texture: nil, size: ground.size)
            overlay.position = ground.position
            overlay.zPosition = 1
            world.addChild(overlay)
            overlayNodes.append(overlay)
            overlayNames.append(nil)
        }
        for structure in farm.structures {
            let area = structure.area
            let node = SKSpriteNode(texture: art.texture(Self.artName(structure.kind), tiles: area.width, area.height))
            node.size = CGSize(width: CGFloat(area.width) * Self.tileSize, height: CGFloat(area.height) * Self.tileSize)
            node.anchorPoint = .zero
            node.position = CGPoint(x: CGFloat(area.x) * Self.tileSize,
                                    y: CGFloat(farm.height - area.y - area.height) * Self.tileSize)
            node.zPosition = 2
            world.addChild(node)
        }
        player.node.zPosition = 4
        world.addChild(player.node)
        player.idle(amount: 0.03, period: 1.8)

        shade.anchorPoint = .zero
        shade.size = mapSize
        shade.zPosition = 10
        shade.alpha = 0
        world.addChild(shade)

        stallMenu.position = CGPoint(x: mapSize.width / 2, y: mapSize.height - 40)
        stallMenu.zPosition = 30
        addChild(stallMenu)
        rucksack.position = CGPoint(x: mapSize.width / 2, y: mapSize.height - 60)
        rucksack.zPosition = 30
        addChild(rucksack)

        hud.position = CGPoint(x: 0, y: mapSize.height)
        hud.zPosition = 20
        addChild(hud)
    }

    private static func artName(_ kind: Structure.Kind) -> String {
        switch kind {
        case .house: "house"
        case .barn: "barn"
        case .shippingBin: "shipping-bin"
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
            let (ground, overlay) = artNames(at: Point(index % farm.width, index / farm.width))
            if groundNames[index] != ground {
                groundNames[index] = ground
                groundNodes[index].texture = art.texture(ground)
            }
            if overlayNames[index] != overlay {
                overlayNames[index] = overlay
                overlayNodes[index].texture = overlay.map { art.texture($0) }
                overlayNodes[index].isHidden = overlay == nil
            }
        }
        redrawActors(animated: false)
        updateLight()
        hud.update(game: game, hand: handText, handIcon: handIcon)
    }

    private func artNames(at point: Point) -> (ground: String, overlay: String?) {
        switch game.farm.tile(at: point)! {
        case .grass, .structure: ("grass", nil)
        case .weeds: ("grass", "weeds")
        case .stone: ("grass", "stone")
        case .stump: ("grass", "stump")
        case .fence: ("grass", art.firstAvailable([fenceArtName(at: point), "fence"]))
        case .path: ("path", nil)
        case .water: ("water", nil)
        case .soil(let soil):
            (soil.isWatered ? "soil-wet" : "soil-dry", soil.planting.map(cropArtName))
        }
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

    private func redrawActors(animated: Bool) {
        player.body.texture = art.texture(Self.playerArtName(game.player.facing))
        player.step(to: scenePosition(of: game.player.position), animated: animated)
        for animal in game.barn.animals {
            let actor: Actor
            if let existing = animals[animal.id] {
                actor = existing
            } else {
                actor = Actor(texture: art.texture(animal.species == .cow ? "cow" : "chicken"), size: Self.tileSize)
                actor.node.zPosition = 3
                actor.node.position = scenePosition(of: animal.position)
                world.addChild(actor.node)
                actor.idle(amount: animal.species == .cow ? 0.03 : 0.06, period: animal.species == .cow ? 2.2 : 1.0)
                animals[animal.id] = actor
            }
            // Kenney's animals face right: they turn to face where they go.
            actor.step(to: scenePosition(of: animal.position), animated: animated, flips: true,
                       hop: animal.species == .chicken ? 4 : 1.5)
        }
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
        case .harvested(let crop, let point):
            let icon = art.texture(art.firstAvailable(Item.produce(crop).iconNames))
            Effects.pickUp(icon, from: scenePosition(of: point), to: scenePosition(of: game.player.position),
                           tileSize: Self.tileSize, in: world)
        case .petted(let animal):
            Effects.heart(above: scenePosition(of: animal.position), in: world)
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
        }
    }

    private var handText: String {
        switch hand {
        case .tool(let tool): tool.name
        case .seeds(let crop): "\(crop.name) seeds ×\(game.player.inventory.count(of: .seeds(crop)))"
        }
    }

    // MARK: Turning input into actions

    private func perform(_ action: Action) {
        let origin = scenePosition(of: game.player.position)
        do throws(ActionError) {
            let events = try game.perform(action)
            if case .use(let tool) = action {
                sound.play(Self.soundName(tool), volume: 0.7)
                Effects.swing(art.texture(tool.iconName), from: origin, facing: game.player.facing,
                              tileSize: Self.tileSize, in: world)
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
        if case .seeds(let crop) = hand, crop.season != game.date.season { hand = .tool(.hoe) }
        run(.sequence([.fadeAlpha(to: 0.6, duration: 0.15), .fadeAlpha(to: 1, duration: 0.6)]))
    }

    public override func update(_ currentTime: TimeInterval) {
        defer { lastUpdate = currentTime }
        guard let last = lastUpdate, !stallMenu.isOpen, !rucksack.isOpen else { return }
        timeBank += min(currentTime - last, 0.25)
        var minutes = 0
        while timeBank >= secondsPerGameMinute {
            timeBank -= secondsPerGameMinute
            minutes += 1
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
