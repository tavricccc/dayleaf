import SwiftUI

/// Colors of the light or the dark appearance; see `crates/dayleaf-mobile-ffi/src/theme.rs`.
struct Theme: Decodable, Identifiable, Equatable {
    var id: String
    var nameZhTw: String
    var dark: Bool
    var frameBg: HexColor
    var editorBg: HexColor
    var popupBg: HexColor
    var cardBg: HexColor
    var text: HexColor
    var textMuted: HexColor
    var textDim: HexColor
    var onText: HexColor
    var border: HexColor
    var error: HexColor
    var late: HexColor
    var codeBlock, codeInline, highlight: HexColor
    var quoteBar, rule, tableFrame, tableLine, tableHead: HexColor
    var alerts: [HexColor]
    /// Colors of source text, by the number of `Span.Kind.token`; that of headings is `headingColor`.
    var syntax: [HexColor]
    static let headingColor = 7
    /// Chosen by the user; not part of what the core knows.
    var hue: Hue?
    /// Changes with the font and the text size of the system, so that everything is drawn again.
    var fonts: String?

    var accent: Accent { Accent.of(hue ?? .leaf, dark: dark) }
    /// Controls that are not chosen.
    var ink: Color { text.color }
    /// Text on `ink`.
    var onInk: Color { onText.color }
    /// Behind chosen rows, tabs and segments: black 6% light, white 11% dark.
    var chosen: Color { dark ? .white.opacity(0.11) : .black.opacity(0.06) }
    /// Quiet wash behind fields and chips.
    var wash: Color { chosen }
    /// Hairline edge of glass and dark paper: black 7% light, white 8% dark.
    var glassEdge: Color { dark ? .white.opacity(0.08) : .black.opacity(0.07) }
    /// Ground of folders.
    var folder: Color { Color(uiColor: UIColor(hex: dark ? 0x1D201E : 0xF3F4F2)) }
    /// Note cards, dialogs and menus.
    var paper: Color { Color(uiColor: UIColor(hex: dark ? 0x161817 : 0xFFFFFF)) }
    /// Hairlines separating sections and rows.
    var line: Color { Color(uiColor: UIColor(hex: dark ? 0x1E201E : 0xEDEDEB)) }
    /// Faint rings and days outside the month.
    var faint: Color { Color(uiColor: UIColor(hex: dark ? 0x4A4F4B : 0xC3C7C4)) }
    /// Quiet accent for lines of written days.
    var accentQuiet: Color { Color(uiColor: UIColor(hex: dark ? 0x4C6A58 : 0xA9C4B3)) }
    /// Written on `editorBg`, in the shade of the ground: panels, cards and empty days.
    var panel: Color { cardBg.color }

    static let tags = ["NOTE", "TIP", "IMPORTANT", "WARNING", "CAUTION"]
    static let titles = ["備註", "提示", "重要", "警告", "注意"]
    static let alertSymbols = [
        "info.circle", "lightbulb", "exclamationmark.circle", "exclamationmark.triangle", "exclamationmark.octagon",
    ]

    static let all = DayleafCore.themes()
}

/// A color written as `#RRGGBBAA`.
struct HexColor: Decodable, Equatable {
    let ui: UIColor
    var color: Color { Color(uiColor: ui) }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard text.count == 9, let value = UInt32(text.dropFirst(), radix: 16) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: text)
        }
        func channel(_ shift: UInt32) -> CGFloat { CGFloat((value >> shift) & 0xFF) / 255 }
        ui = UIColor(red: channel(24), green: channel(16), blue: channel(8), alpha: channel(0))
    }
}

/// What the user chose under 外觀.
@MainActor
@Observable
final class Appearance {
    static let sizes: ClosedRange<Double> = 12...22

    /// Theme identifier, or `nil` to follow the system.
    var themeID: String? {
        didSet { UserDefaults.standard.set(themeID, forKey: "theme") }
    }

    var textSize: Double {
        didSet { UserDefaults.standard.set(textSize, forKey: "textSize") }
    }

    var hue: Hue {
        didSet { UserDefaults.standard.set(hue.rawValue, forKey: "accent") }
    }

    var typeface: Typeface {
        didSet {
            Typeface.current = typeface
            UserDefaults.standard.set(typeface.id, forKey: "typeface")
        }
    }

    init() {
        FontFiles.register()
        let typeface = UserDefaults.standard.string(forKey: "typeface").flatMap(Typeface.with) ?? .system
        Typeface.current = typeface
        self.typeface = typeface
        let id = UserDefaults.standard.string(forKey: "theme")
        themeID = Theme.all.contains { $0.id == id } ? id : nil
        let size = UserDefaults.standard.double(forKey: "textSize")
        textSize = Self.sizes.contains(size) ? size : 16
        hue = (UserDefaults.standard.object(forKey: "accent") as? Int).flatMap(Hue.init) ?? .leaf
    }

    private var chosen: Theme? { Theme.all.first { $0.id == themeID } }

    /// `nil` lets the system decide between light and dark.
    var colorScheme: ColorScheme? { chosen.map { $0.dark ? .dark : .light } }

    func theme(for scheme: ColorScheme, typeSize: DynamicTypeSize) -> Theme {
        let automatic = scheme == .dark ? "night" : "day"
        var theme = chosen ?? Theme.all.first { $0.id == automatic } ?? Theme.all[0]
        theme.hue = hue
        theme.fonts = "\(typeface.look) \(typeSize)"
        return theme
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.all[0]
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}
