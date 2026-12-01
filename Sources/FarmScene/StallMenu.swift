import FarmEngine
import SpriteKit

/// The stall's list of offers, over the farm. Up and down choose, Enter (or
/// Space, or E) buys, Escape closes.
@MainActor
final class StallMenu: SKNode {
    private let panel: SKSpriteNode
    private let titleLabel = StallMenu.label(size: 15)
    private let footerLabel = StallMenu.label(size: 12)
    private var rows: [(name: SKLabelNode, price: SKLabelNode)] = []
    private let highlight: SKSpriteNode
    private(set) var offers: [Offer] = []
    private(set) var selection = 0
    private let rowHeight: CGFloat = 22
    private let width: CGFloat

    init(width: CGFloat) {
        self.width = width
        panel = SKSpriteNode(color: SKColor(red: 0.22, green: 0.16, blue: 0.1, alpha: 0.96), size: .zero)
        highlight = SKSpriteNode(color: SKColor(red: 1, green: 0.85, blue: 0.4, alpha: 0.25), size: CGSize(width: width - 24, height: 20))
        super.init()
        panel.anchorPoint = CGPoint(x: 0.5, y: 1)
        addChild(panel)
        addChild(highlight)
        titleLabel.fontColor = SKColor(red: 1, green: 0.9, blue: 0.55, alpha: 1)
        addChild(titleLabel)
        footerLabel.fontColor = SKColor(white: 0.8, alpha: 1)
        addChild(footerLabel)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    private static func label(size: CGFloat) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.fontSize = size
        label.fontColor = .white
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .center
        return label
    }

    var isOpen: Bool { !isHidden }

    var selectedOffer: Offer? {
        offers.indices.contains(selection) ? offers[selection] : nil
    }

    /// Opens (or refreshes) the list for `game`, keeping the selection on
    /// the same row when it can.
    func show(_ game: Game) {
        offers = game.offers
        selection = min(selection, max(0, offers.count - 1))
        for row in rows {
            row.name.removeFromParent()
            row.price.removeFromParent()
        }
        rows = []
        let height = CGFloat(offers.count) * rowHeight + 70
        panel.size = CGSize(width: width, height: height)
        panel.position = .zero
        let left = -width / 2 + 16
        titleLabel.text = "The stall · you have \(game.player.money)G and \(game.player.inventory.count(of: .lumber)) lumber"
        titleLabel.position = CGPoint(x: left, y: -20)
        for (index, offer) in offers.enumerated() {
            let y = -48 - CGFloat(index) * rowHeight
            let name = Self.label(size: 13)
            name.text = offer.detail
            name.position = CGPoint(x: left + 8, y: y)
            let price = Self.label(size: 13)
            price.horizontalAlignmentMode = .right
            price.text = game.price(of: offer)?.text ?? ""
            price.position = CGPoint(x: width / 2 - 24, y: y)
            addChild(name)
            addChild(price)
            rows.append((name, price))
        }
        footerLabel.text = "↑ ↓ choose   Enter buy   Esc close"
        footerLabel.position = CGPoint(x: left, y: -height + 16)
        moveHighlight()
        isHidden = false
    }

    func close() {
        isHidden = true
    }

    func move(by delta: Int) {
        guard !offers.isEmpty else { return }
        selection = (selection + delta + offers.count) % offers.count
        moveHighlight()
    }

    private func moveHighlight() {
        highlight.isHidden = offers.isEmpty
        highlight.position = CGPoint(x: 0, y: -48 - CGFloat(selection) * rowHeight)
    }
}
