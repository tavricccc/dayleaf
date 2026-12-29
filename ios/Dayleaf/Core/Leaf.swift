import SwiftUI

/// Shared, symmetric corner radii for SwiftUI and the text editor.
struct Leaf: InsettableShape {
    nonisolated let radius: CGFloat
    private nonisolated let margin: CGFloat

    private nonisolated init(_ radius: CGFloat, margin: CGFloat = 0) {
        self.radius = radius
        self.margin = margin
    }

    nonisolated static let sheet = Leaf(18)
    nonisolated static let card = Leaf(16)
    nonisolated static let panel = Leaf(14)
    nonisolated static let day = Leaf(12)
    nonisolated static let row = Leaf(10)
    nonisolated static let chip = Leaf(9)
    nonisolated static let small = Leaf(6)
    nonisolated static let mark = Leaf(3)

    nonisolated func scaled(_ side: CGFloat, of full: CGFloat) -> Leaf { Leaf(radius * side / full) }
    nonisolated static func box(_ side: CGFloat) -> Leaf { small.scaled(side, of: 22) }
    nonisolated static func dot(_ side: CGFloat) -> Leaf { Leaf(side / 2) }

    nonisolated func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: radius, style: .continuous).inset(by: margin).path(in: rect)
    }

    nonisolated func inset(by amount: CGFloat) -> Leaf { Leaf(radius, margin: margin + amount) }

    nonisolated func bezier(in rect: CGRect, top: Bool = true, bottom: Bool = true) -> UIBezierPath {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: top ? radius : 0, bottomLeadingRadius: bottom ? radius : 0,
            bottomTrailingRadius: bottom ? radius : 0, topTrailingRadius: top ? radius : 0, style: .continuous)
        return UIBezierPath(cgPath: shape.path(in: rect).cgPath)
    }
}

/// A rounded background for editor views.
final class LeafView: UIView {
    private let leaf: Leaf

    override class var layerClass: AnyClass { CAShapeLayer.self }
    private var shape: CAShapeLayer { layer as! CAShapeLayer }

    var fill: UIColor = .clear {
        didSet { shape.fillColor = fill.cgColor }
    }

    init(_ leaf: Leaf, fill: UIColor = .clear) {
        self.leaf = leaf
        self.fill = fill
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        shape.fillColor = fill.cgColor
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        shape.path = leaf.path(in: bounds).cgPath
        if layer.shadowOpacity > 0 { layer.shadowPath = shape.path }
    }
}

extension UIView {
    /// Cuts this view to `leaf`. Its size has to be known, and stay.
    func clip(to leaf: Leaf) {
        let mask = CAShapeLayer()
        mask.path = leaf.path(in: bounds).cgPath
        layer.mask = mask
    }
}

/// The box of a task where it is drawn by hand.
enum TaskBox {
    static func draw(in rect: CGRect, isDone: Bool, theme: Theme) {
        let side = rect.width
        guard isDone else {
            theme.textDim.ui.setStroke()
            let box = Leaf.box(side).bezier(in: rect.insetBy(dx: 0.8, dy: 0.8))
            box.lineWidth = 1.6
            box.stroke()
            return
        }
        theme.accent.fill.setFill()
        Leaf.box(side).bezier(in: rect).fill()
        let check = UIBezierPath()
        check.move(to: CGPoint(x: rect.minX + side * 0.25, y: rect.midY + side * 0.03))
        check.addLine(to: CGPoint(x: rect.minX + side * 0.43, y: rect.midY + side * 0.21))
        check.addLine(to: CGPoint(x: rect.maxX - side * 0.25, y: rect.midY - side * 0.21))
        check.lineWidth = side / 9
        check.lineCapStyle = .round
        check.lineJoinStyle = .round
        theme.accent.onFill.setStroke()
        check.stroke()
    }
}
