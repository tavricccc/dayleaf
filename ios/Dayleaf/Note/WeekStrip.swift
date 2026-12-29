import SwiftUI

/// Seven dates with the diary length and outstanding task count for each day.
struct WeekStrip: View {
    let day: Date
    let facts: MonthFacts
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    /// Pure formula from `docs/design/README.md`:
    /// `5 + 33 * sqrt(min(characters, 800) / 800)` when written, `2` when empty.
    static func lineHeight(characters: Int) -> CGFloat {
        guard characters > 0 else { return 2 }
        let ratio = min(Double(characters), 800.0) / 800.0
        return CGFloat(5.0 + 33.0 * sqrt(ratio))
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Day.week(of: day), id: \.self) { date in
                let selected = Day.isSame(day, date)
                let count = facts.open(on: date)
                let length = facts.characters[date] ?? 0
                Button { _ = library.show(day: date) } label: {
                    VStack(spacing: 4) {
                        Text(Day.weekday(of: date, .narrow))
                            .interfaceFont(13, style: .footnote)
                            .foregroundStyle(theme.textMuted.color)
                        Text(Day.number(of: date).formatted())
                            .font(.system(size: 17, weight: selected ? .medium : .light))
                            .monospacedDigit()
                            .foregroundStyle(selected || Day.isSame(date, .now) ? theme.accent.text.color : theme.text.color)
                        Capsule()
                            .fill(length > 0 ? theme.accent.fill.color : Color.clear)
                            .frame(width: Self.lineHeight(characters: length) * 0.65, height: 2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(selected ? theme.chosen : Color.clear, in: Capsule())
                    .overlay(alignment: .topTrailing) {
                        if count > 0 {
                            Circle().fill(theme.accent.fill.color).frame(width: 4.5, height: 4.5)
                                .padding(.top, 10).padding(.trailing, 7)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Day.title(of: date))
                .accessibilityValue([facts.written.contains(date) ? "寫過" : nil, count > 0 ? "\(count) 件待辦" : nil]
                    .compactMap { $0 }.joined(separator: "，"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .sensoryFeedback(.selection, trigger: day)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week")
    }
}
