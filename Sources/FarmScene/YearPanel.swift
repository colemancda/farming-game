import FarmEngine
import SpriteKit

/// The summary of a year, shown the morning after the last night of
/// winter. Any key closes it.
@MainActor
final class YearPanel: SKNode {
    private let width: CGFloat
    private var content = SKNode()

    init(width: CGFloat) {
        self.width = width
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
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        return label
    }

    func show(_ tally: YearTally) {
        content.removeFromParent()
        content = SKNode()
        addChild(content)
        let lines = tally.lines
        let height = CGFloat(lines.count) * 26 + 110
        let panel = SKSpriteNode(color: SKColor(red: 0.22, green: 0.16, blue: 0.1, alpha: 0.97),
                                 size: CGSize(width: width, height: height))
        panel.anchorPoint = CGPoint(x: 0.5, y: 1)
        content.addChild(panel)
        let gold = SKColor(red: 1, green: 0.9, blue: 0.55, alpha: 1)
        let title = Self.label("Year \(tally.year) is over", size: 18, color: gold)
        title.position = CGPoint(x: 0, y: -28)
        content.addChild(title)
        for (index, line) in lines.enumerated() {
            let label = Self.label(line, size: 14)
            label.position = CGPoint(x: 0, y: -66 - CGFloat(index) * 26)
            content.addChild(label)
        }
        let footer = Self.label("Spring comes again. Press any key.", size: 12, color: SKColor(white: 0.8, alpha: 1))
        footer.position = CGPoint(x: 0, y: -height + 20)
        content.addChild(footer)
        isHidden = false
    }
}
