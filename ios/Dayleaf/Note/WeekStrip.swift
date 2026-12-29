import SwiftUI

/// The selected week. Horizontal swipes change the date by seven days.
struct WeekStrip: View {
    let day: Date
    let isWide: Bool
    let facts: MonthFacts
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Day.week(of: day), id: \.self) { date in
                cell(date, isWritten: facts.written.contains(date), tasks: facts.open(on: date))
            }
        }
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .frame(height: 58)
        .sensoryFeedback(.selection, trigger: day)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week")
    }

    private func cell(_ date: Date, isWritten: Bool, tasks: Int) -> some View {
        let isShown = Day.isSame(date, day)
        let isToday = Day.isSame(date, .now)
        let colors: (name: Color, number: Color) = isShown
            ? (theme.accent.onFill.color.opacity(0.85), theme.accent.onFill.color)
            : (theme.textMuted.color, isToday ? theme.accent.text.color : theme.text.color)
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 0))
        return Button { _ = library.show(day: date) } label: {
            layout {
                Text(Day.weekday(of: date, .narrow)).interfaceFont(13, style: .footnote).foregroundStyle(colors.name)
                Text(Day.number(of: date).formatted()).interfaceFont(17, bold: true).foregroundStyle(colors.number)
            }
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                HStack(spacing: 3) {
                    ForEach(0..<min(tasks, 3), id: \.self) { _ in
                        Leaf.dot(4).fill(isShown ? theme.accent.onFill.color.opacity(0.8) : theme.textMuted.color)
                            .frame(width: 4, height: 4)
                    }
                }
                .padding(.bottom, 5)
            }
            .background(
                isShown ? theme.accent.fill.color : isWritten ? theme.accent.soft.color : .clear, in: Leaf.day)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.94))
        .accessibilityLabel(Day.title(of: date))
        .accessibilityValue([isWritten ? "寫過" : nil, tasks > 0 ? "\(tasks) 件待辦" : nil].compactMap { $0 }.joined(separator: "，"))
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}
