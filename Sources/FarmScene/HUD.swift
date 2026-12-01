import FarmEngine
import SpriteKit

/// The band above the farm: date, time, weather, money, stamina, the tool in
/// hand, and a line for messages.
@MainActor
final class HUD: SKNode {
    static let height: CGFloat = 64

    private let dateLabel = HUD.label()
    private let statusLabel = HUD.label()
    private let handLabel = HUD.label()
    private let messageLabel = HUD.label()
    private let handIcon = SKSpriteNode(color: .clear, size: CGSize(width: 20, height: 20))
    private let weatherLabel = HUD.label()
    private let festivalLabel = HUD.label()
    private let todayIcon = SKSpriteNode(color: .clear, size: CGSize(width: 18, height: 18))
    private let tomorrowIcon = SKSpriteNode(color: .clear, size: CGSize(width: 18, height: 18))
    private let coinIcon = SKSpriteNode(color: .clear, size: CGSize(width: 16, height: 16))
    private let art: ArtBook
    private let staminaBack = SKSpriteNode(color: SKColor(white: 0.2, alpha: 1), size: CGSize(width: 120, height: 10))
    private let staminaBar = SKSpriteNode(color: .green, size: CGSize(width: 120, height: 10))
    private var messageGeneration = 0

    init(width: CGFloat, art: ArtBook) {
        self.art = art
        super.init()
        let background = SKSpriteNode(color: SKColor(red: 0.22, green: 0.16, blue: 0.1, alpha: 0.95),
                                      size: CGSize(width: width, height: HUD.height))
        background.anchorPoint = .zero
        addChild(background)

        dateLabel.position = CGPoint(x: 10, y: 44)
        statusLabel.position = CGPoint(x: width - 140, y: 26)
        statusLabel.horizontalAlignmentMode = .right
        handLabel.position = CGPoint(x: 34, y: 26)
        handIcon.position = CGPoint(x: 18, y: 31)
        addChild(handIcon)
        messageLabel.position = CGPoint(x: 10, y: 8)
        messageLabel.fontColor = SKColor(red: 1, green: 0.9, blue: 0.55, alpha: 1)
        festivalLabel.fontColor = SKColor(red: 1, green: 0.8, blue: 0.5, alpha: 1)
        for label in [dateLabel, statusLabel, handLabel, messageLabel, weatherLabel, festivalLabel] { addChild(label) }
        for icon in [todayIcon, tomorrowIcon, coinIcon] { addChild(icon) }
        coinIcon.texture = art.texture("icon-coin")

        staminaBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        staminaBar.anchorPoint = CGPoint(x: 0, y: 0.5)
        staminaBack.position = CGPoint(x: width - 130, y: 31)
        staminaBar.position = staminaBack.position
        addChild(staminaBack)
        addChild(staminaBar)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    private static func label() -> SKLabelNode {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.fontSize = 13
        label.fontColor = .white
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .baseline
        return label
    }

    func update(game: Game, hand: String, handIcon icon: SKTexture? = nil) {
        handIcon.texture = icon
        handIcon.isHidden = icon == nil
        // date · time · [today] weather · tomorrow [icon] · festival
        dateLabel.text = "\(game.date.text)   \(game.clock.text)"
        todayIcon.texture = art.texture(game.weather.iconName)
        todayIcon.position = CGPoint(x: dateLabel.frame.maxX + 22, y: 49)
        weatherLabel.text = "\(game.weather.name) · tomorrow"
        weatherLabel.position = CGPoint(x: todayIcon.position.x + 14, y: 44)
        tomorrowIcon.texture = art.texture(game.forecast.iconName)
        tomorrowIcon.position = CGPoint(x: weatherLabel.frame.maxX + 14, y: 49)
        festivalLabel.text = Festival.on(game.date)?.name ?? ""
        festivalLabel.position = CGPoint(x: tomorrowIcon.position.x + 18, y: 44)
        statusLabel.text = "\(game.player.money)G"
        coinIcon.position = CGPoint(x: statusLabel.frame.minX - 12, y: 31)
        let stamina = game.player.stamina
        let share = CGFloat(stamina.current) / CGFloat(stamina.maximum)
        staminaBar.size.width = 120 * share
        staminaBar.color = switch stamina.fatigue {
        case .rested: .green
        case .tired: .yellow
        case .weary, .exhausted: .red
        }
        let player = game.player
        handLabel.text = "\(hand)   Water: \(player.water)/\(player.waterCapacity)   Lumber: \(player.inventory.count(of: .lumber))"
    }

    /// Shows `text` for a few seconds.
    func flash(_ text: String, seconds: TimeInterval = 3) {
        messageGeneration += 1
        let generation = messageGeneration
        messageLabel.text = text
        run(.sequence([.wait(forDuration: seconds), .run { [weak self] in
            guard let self, self.messageGeneration == generation else { return }
            self.messageLabel.text = ""
        }]))
    }
}
