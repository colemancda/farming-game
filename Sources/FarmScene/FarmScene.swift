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
    private let playerNode = SKSpriteNode()
    private var animalNodes: [Int: SKSpriteNode] = [:]
    private let shade = SKSpriteNode(color: .black, size: .zero)
    private let hud: HUD
    var stallMenu: StallMenu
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
        playerNode.size = CGSize(width: Self.tileSize, height: Self.tileSize)
        playerNode.zPosition = 4
        world.addChild(playerNode)

        shade.anchorPoint = .zero
        shade.size = mapSize
        shade.zPosition = 10
        shade.alpha = 0
        world.addChild(shade)

        stallMenu.position = CGPoint(x: mapSize.width / 2, y: mapSize.height - 40)
        stallMenu.zPosition = 30
        addChild(stallMenu)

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
        hud.update(game: game, hand: handText)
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
        let player = game.player
        playerNode.texture = art.texture(Self.playerArtName(player.facing))
        move(playerNode, to: scenePosition(of: player.position), animated: animated)
        for animal in game.barn.animals {
            let node: SKSpriteNode
            if let existing = animalNodes[animal.id] {
                node = existing
            } else {
                node = SKSpriteNode(texture: art.texture(animal.species == .cow ? "cow" : "chicken"))
                node.size = CGSize(width: Self.tileSize, height: Self.tileSize)
                node.zPosition = 3
                node.position = scenePosition(of: animal.position)
                world.addChild(node)
                animalNodes[animal.id] = node
            }
            move(node, to: scenePosition(of: animal.position), animated: animated)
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

    private func move(_ node: SKNode, to position: CGPoint, animated: Bool) {
        guard node.position != position else { return }
        node.removeAction(forKey: "move")
        if animated {
            node.run(.move(to: position, duration: 0.12), withKey: "move")
        } else {
            node.position = position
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

    private var handText: String {
        switch hand {
        case .tool(let tool): tool.name
        case .seeds(let crop): "\(crop.name) seeds ×\(game.player.inventory.count(of: .seeds(crop)))"
        }
    }

    // MARK: Turning input into actions

    private func perform(_ action: Action) {
        do throws(ActionError) {
            let events = try game.perform(action)
            if case .use(let tool) = action { sound.play(Self.soundName(tool), volume: 0.7) }
            for event in events {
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
        hud.update(game: game, hand: handText)
    }

    private func endDay() {
        let report = game.sleep()
        sound.play("new-day", volume: 0.6)
        var text = report.text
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
        guard let last = lastUpdate, !stallMenu.isOpen else { return }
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
            hud.update(game: game, hand: handText)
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
        hud.update(game: game, hand: handText)
    }
}
