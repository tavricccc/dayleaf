import SwiftUI

/// Equal continuous corner radii from `docs/design/README.md`.
/// Kept under `Leaf` for minimal churn during the redesign; all corners are now equal and continuous.
struct Leaf: InsettableShape {
    nonisolated let radius: CGFloat
    private nonisolated let margin: CGFloat

    nonisolated var large: CGFloat { radius }
    nonisolated var small: CGFloat { radius }

    private nonisolated init(_ radius: CGFloat, margin: CGFloat = 0) {
        (self.radius, self.margin) = (radius, margin)
    }

    /// Dialogs and sheets.
    nonisolated static let sheet = Leaf(20)
    /// Note cards and folders.
    nonisolated static let card = Leaf(14)
    /// Panels and groups.
    nonisolated static let panel = Leaf(14)
    /// Days and controls.
    nonisolated static let day = Leaf(12)
    /// Rows, buttons, fields and menus.
    nonisolated static let row = Leaf(12)
    nonisolated static let chip = Leaf(12)
    /// Code and small marks.
    nonisolated static let small = Leaf(6)
    /// Behind a few letters in a text.
    nonisolated static let mark = Leaf(6)

    /// The same shape for something `side` tall, where this one belongs to something as tall as `full`.
    nonisolated func scaled(_ side: CGFloat, of full: CGFloat) -> Leaf {
        Leaf(radius * side / full)
    }

    /// The circle of a task, of any size.
    nonisolated static func box(_ side: CGFloat) -> Leaf { Leaf(side / 2) }
    /// A dot that stands for something.
    nonisolated static func dot(_ side: CGFloat) -> Leaf { Leaf(side / 2) }

    nonisolated func path(in rect: CGRect) -> Path {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return margin == 0 ? shape.path(in: rect) : shape.inset(by: margin).path(in: rect)
    }

    nonisolated func inset(by amount: CGFloat) -> Leaf { Leaf(radius, margin: margin + amount) }

    /// For what is drawn by hand. What is drawn in parts from top to bottom is only round at its ends.
    nonisolated func bezier(in rect: CGRect, top: Bool = true, bottom: Bool = true) -> UIBezierPath {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: top ? radius : 0, bottomLeadingRadius: bottom ? radius : 0,
            bottomTrailingRadius: bottom ? radius : 0, topTrailingRadius: top ? radius : 0, style: .continuous)
        return UIBezierPath(cgPath: shape.path(in: rect).cgPath)
    }
}

/// A rounded surface of one color, for the views of the editor.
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

/// The circle checkbox of a task where it is drawn by hand.
enum TaskBox {
    static func draw(in rect: CGRect, isDone: Bool, theme: Theme) {
        let side = rect.width
        guard isDone else {
            theme.textDim.ui.setStroke()
            let circle = UIBezierPath(ovalIn: rect.insetBy(dx: 0.9, dy: 0.9))
            circle.lineWidth = 1.5
            circle.stroke()
            return
        }
        theme.accent.fill.setFill()
        UIBezierPath(ovalIn: rect).fill()
        let check = UIBezierPath()
        check.move(to: CGPoint(x: rect.minX + side * 0.27, y: rect.midY + side * 0.02))
        check.addLine(to: CGPoint(x: rect.minX + side * 0.43, y: rect.midY + side * 0.19))
        check.addLine(to: CGPoint(x: rect.maxX - side * 0.26, y: rect.midY - side * 0.18))
        check.lineWidth = max(1.6, side / 9.5)
        check.lineCapStyle = .round
        check.lineJoinStyle = .round
        theme.accent.onFill.setStroke()
        check.stroke()
    }
}
