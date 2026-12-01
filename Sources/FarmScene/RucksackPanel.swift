import FarmEngine
import SpriteKit

/// What the farmer carries, over the farm: the tools (a star on upgraded
/// ones), then every stack in the rucksack with its count. I or Escape
/// closes it.
@MainActor
final class RucksackPanel: SKNode {
    private let width: CGFloat
    private let art: ArtBook
    private var content = SKNode()
    private let columns = 8
    private let slot: CGFloat = 44

    init(width: CGFloat, art: ArtBook) {
        self.width = width
        self.art = art
        super.init()
        addChild(content)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    var isOpen: Bool { !isHidden }

    func close() { isHidden = true }

    private static func label(_ text: String, size: CGFloat, color: SKColor = .white) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = text
        label.fontSize = size
        label.fontColor = color
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .center
        return label
    }

    /// One square with an icon, and a count or a mark in its corner.
    private func slotNode(icon: String, corner: String?, at position: CGPoint) -> SKNode {
        let node = SKNode()
        node.position = position
        let back = SKSpriteNode(color: SKColor(red: 0.42, green: 0.3, blue: 0.18, alpha: 1),
                                size: CGSize(width: slot - 4, height: slot - 4))
        node.addChild(back)
        let sprite = SKSpriteNode(texture: art.texture(icon), size: CGSize(width: 32, height: 32))
        node.addChild(sprite)
        if let corner {
            let text = Self.label(corner, size: 11)
            text.horizontalAlignmentMode = .right
            text.verticalAlignmentMode = .bottom
            text.position = CGPoint(x: slot / 2 - 4, y: -slot / 2 + 3)
            let shadow = Self.label(corner, size: 11, color: .black)
            shadow.horizontalAlignmentMode = .right
            shadow.verticalAlignmentMode = .bottom
            shadow.position = CGPoint(x: text.position.x + 1, y: text.position.y - 1)
            node.addChild(shadow)
            node.addChild(text)
        }
        return node
    }

    /// Opens (or refreshes) the panel for `game`.
    func show(_ game: Game) {
        content.removeFromParent()
        content = SKNode()
        addChild(content)

        let player = game.player
        let stacks = player.inventory.stacks
        let itemRows = max(1, (stacks.count + columns - 1) / columns)
        let height = 60 + slot + 30 + CGFloat(itemRows) * slot + 40
        let panel = SKSpriteNode(color: SKColor(red: 0.22, green: 0.16, blue: 0.1, alpha: 0.96),
                                 size: CGSize(width: width, height: height))
        panel.anchorPoint = CGPoint(x: 0.5, y: 1)
        content.addChild(panel)

        let left = -width / 2 + 16
        let title = Self.label("Rucksack · \(player.money)G", size: 15, color: SKColor(red: 1, green: 0.9, blue: 0.55, alpha: 1))
        title.position = CGPoint(x: left, y: -20)
        content.addChild(title)

        let firstX = -CGFloat(columns) * slot / 2 + slot / 2
        let toolsY: CGFloat = -50 - slot / 2
        for (index, tool) in Tool.allCases.enumerated() {
            let position = CGPoint(x: firstX + CGFloat(index) * slot, y: toolsY)
            content.addChild(slotNode(icon: tool.iconName, corner: player.isUpgraded(tool) ? "★" : nil, at: position))
        }

        let itemsTop = toolsY - slot / 2 - 24
        if stacks.isEmpty {
            let empty = Self.label("Nothing yet.", size: 13, color: SKColor(white: 0.8, alpha: 1))
            empty.position = CGPoint(x: left, y: itemsTop - slot / 2)
            content.addChild(empty)
        }
        for (index, stack) in stacks.enumerated() {
            let position = CGPoint(x: firstX + CGFloat(index % columns) * slot,
                                   y: itemsTop - slot / 2 - CGFloat(index / columns) * slot)
            let icon = art.firstAvailable(stack.item.iconNames)
            let star = if case .fineProduce = stack.item { "★" } else { "" }
            content.addChild(slotNode(icon: icon, corner: "\(star)\(stack.count)", at: position))
        }

        let footer = Self.label("★ upgraded   I or Esc close", size: 12, color: SKColor(white: 0.8, alpha: 1))
        footer.position = CGPoint(x: left, y: -height + 16)
        content.addChild(footer)
        isHidden = false
    }
}
