import SwiftUI

/// Seven dates with the diary length and outstanding task count for each day.
struct WeekStrip: View {
    let dates: [Date]
    let day: Date
    let month: Date
    let fraction: CGFloat
    let facts: MonthFacts
    let tap: (Date) -> Void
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
            ForEach(dates, id: \.self) { date in
                let selected = Day.isSame(day, date)
                let count = facts.open(on: date)
                let bar = facts.barWidth(for: date)
                Button { tap(date) } label: {
                    VStack(spacing: 4) {
                        Text(Day.number(of: date).formatted())
                            .font(.system(size: 17, weight: selected ? .medium : .light))
                            .monospacedDigit()
                            .foregroundStyle(selected || Day.isSame(date, .now) ? theme.accent.text.color : theme.text.color)
                        Capsule()
                            .fill(bar != nil ? theme.accent.fill.color : Color.clear)
                            .frame(width: bar ?? 2, height: 2)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                .opacity(Day.month(of: date) == Day.month(of: month) ? 1 : 1 - 0.65 * fraction)
                .accessibilityLabel(Day.title(of: date))
                .accessibilityValue([facts.written.contains(date) ? "寫過" : nil, count > 0 ? "\(count) 件待辦" : nil]
                    .compactMap { $0 }.joined(separator: "，"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
    }
}
