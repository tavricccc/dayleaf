import SwiftUI

/// The colors to choose from for the accent, the default first; folders are always gray. The numbers
/// are stored, and the same as in `crates/dayleaf-theme/src/accent.rs`.
enum Hue: Int, CaseIterable, Identifiable, Decodable {
    case leaf = 10, blue = 0, cyan = 9, teal = 6, green = 2, yellow = 5, orange = 1, pink = 4, magenta = 7, purple = 3, gray = 8

    var id: Int { rawValue }

    var ui: UIColor {
        switch self {
        case .leaf: UIColor(hex: 0x3F7A56)
        case .blue: UIColor(hex: 0x2B7FFE)
        case .cyan: UIColor(hex: 0x0091B8)
        case .teal: UIColor(hex: 0x009589)
        case .green: UIColor(hex: 0x019866)
        case .yellow: UIColor(hex: 0xF0B001)
        case .orange: UIColor(hex: 0xFF6801)
        case .pink: UIColor(hex: 0xF63299)
        case .magenta: UIColor(hex: 0x8A0094)
        case .purple: UIColor(hex: 0x7007E7)
        case .gray: UIColor(hex: 0x52525C)
        }
    }

    var color: Color { Color(uiColor: ui) }

    var name: String {
        switch self {
        case .leaf: "葉綠"
        case .blue: "藍色"
        case .cyan: "湖藍色"
        case .teal: "青綠色"
        case .green: "綠色"
        case .yellow: "黃色"
        case .orange: "橘色"
        case .pink: "桃紅色"
        case .magenta: "紫紅色"
        case .purple: "紫色"
        case .gray: "灰色"
        }
    }
}

/// What is chosen, done or current, and the main button. The same rules, and the same results, as
/// `Accent::of` in `crates/dayleaf-theme/src/accent.rs`.
struct Accent: Equatable {
    /// Checked boxes, the caret, the shown day and the main button.
    let fill: UIColor
    /// Text and check marks on `fill`.
    private(set) var onFill: UIColor
    /// Behind a chosen item, a written day or a chip.
    let soft: UIColor
    /// Text and icons on `soft`, and links.
    private(set) var text: UIColor
    /// Lines of the days that were written on.
    let quiet: UIColor

    private init(_ hue: Hue, dark: Bool) {
        let paper = UIColor(hex: dark ? 0x0D0E0D : 0xFFFFFF)
        onFill = paper
        if dark {
            fill = hue == .leaf ? UIColor(hex: 0x9ED3B2) : hue.ui.mixed(with: .white, share: 0.64)
            soft = hue.ui.mixed(with: paper, share: 0.26)
            text = fill
            quiet = hue == .leaf ? UIColor(hex: 0x4C6A58) : hue.ui.mixed(with: paper, share: 0.42)
        } else {
            fill = hue.ui
            soft = hue.ui.mixed(with: paper, share: 0.15)
            text = hue.ui
            quiet = hue == .leaf ? UIColor(hex: 0xA9C4B3) : hue.ui.mixed(with: paper, share: 0.4)
        }
    }

    private static let all = Hue.allCases.reduce(into: [[Hue: Accent]](repeating: [:], count: 2)) { all, hue in
        all[0][hue] = Accent(hue, dark: false)
        all[1][hue] = Accent(hue, dark: true)
    }

    /// Keep the shared palette intact and resolve foregrounds once for the pairs used on iOS.
    static func palette(_ hue: Hue, dark: Bool) -> Accent { all[dark ? 1 : 0][hue]! }

    private static let readable: [[Hue: Accent]] = all.enumerated().map { index, colors in
        colors.mapValues { original in
            var result = original
            if original.onFill.contrast(to: original.fill) < 4.5 {
                result.onFill = .black
            }
            let ink: UIColor = index == 0 ? .black : .white
            for step in 1...20 where result.text.contrast(to: original.soft) < 6.1 {
                result.text = original.text.mixed(with: ink, share: 1 - CGFloat(step) / 20)
            }
            return result
        }
    }

    static func of(_ hue: Hue, dark: Bool) -> Accent { readable[dark ? 1 : 0][hue]! }
}

extension UIColor {
    convenience init(hex: UInt32) {
        func channel(_ shift: UInt32) -> CGFloat { CGFloat((hex >> shift) & 0xFF) / 255 }
        self.init(red: channel(16), green: channel(8), blue: channel(0), alpha: 1)
    }

    var color: Color { Color(uiColor: self) }

    private var channels: [CGFloat] {
        var (r, g, b): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        getRed(&r, green: &g, blue: &b, alpha: nil)
        return [r, g, b]
    }

    /// `share` of this color and the rest of `other`, mixed in Oklab as `color-mix` does in CSS.
    func mixed(with other: UIColor, share: CGFloat) -> UIColor {
        let (mine, theirs) = (Oklab.lab(of: channels), Oklab.lab(of: other.channels))
        let rgb = Oklab.rgb(of: zip(mine, theirs).map { $1 + ($0 - $1) * Double(share) })
        return UIColor(red: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
    }

    /// Contrast as defined by WCAG, from 1 to 21.
    func contrast(to other: UIColor) -> CGFloat {
        func luminance(_ color: UIColor) -> CGFloat {
            let linear = color.channels.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let (a, b) = (luminance(self), luminance(other))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

}

/// The space that colors are mixed in: lightness, and two axes for the color.
private enum Oklab {
    private static let toCones: [[Double]] = [
        [0.4122214708, 0.5363325363, 0.0514459929],
        [0.2119034982, 0.6806995451, 0.1073969566],
        [0.0883024619, 0.2817188376, 0.6299787005],
    ]
    private static let toLab: [[Double]] = [
        [0.2104542553, 0.7936177850, -0.0040720468],
        [1.9779984951, -2.4285922050, 0.4505937099],
        [0.0259040371, 0.7827717662, -0.8086757660],
    ]
    private static let fromLab: [[Double]] = [
        [1, 0.3963377774, 0.2158037573],
        [1, -0.1055613458, -0.0638541728],
        [1, -0.0894841775, -1.2914855480],
    ]
    private static let fromCones: [[Double]] = [
        [4.0767416621, -3.3077115913, 0.2309699292],
        [-1.2684380046, 2.6097574011, -0.3413193965],
        [-0.0041960863, -0.7034186147, 1.7076147010],
    ]

    private static func apply(_ matrix: [[Double]], _ vector: [Double]) -> [Double] {
        matrix.map { row in zip(row, vector).reduce(0) { sum, pair in sum + pair.0 * pair.1 } }
    }

    static func lab(of rgb: [CGFloat]) -> [Double] {
        let linear = rgb.map { channel -> Double in
            let value = Double(channel)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return apply(toLab, apply(toCones, linear).map { cbrt($0) })
    }

    static func rgb(of lab: [Double]) -> [CGFloat] {
        apply(fromCones, apply(fromLab, lab).map { $0 * $0 * $0 }).map { value -> CGFloat in
            let channel = value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
            return CGFloat(min(max(channel, 0), 1))
        }
    }
}
