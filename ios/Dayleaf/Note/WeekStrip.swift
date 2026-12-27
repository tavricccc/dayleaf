import SwiftUI

/// The week as a row of seven leaves; swiping goes to other weeks.
struct WeekStrip: View {
    static let height: CGFloat = 60

    let day: Date
    /// The name of a day stands beside its number, and there are buttons for the other weeks.
    let isWide: Bool
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme
    /// The weeks are counted from that of this day.
    private let origin: Date
    @State private var week: Int?

    private static let reach = -520...104

    init(day: Date, isWide: Bool) {
        (self.day, self.isWide, origin) = (day, isWide, Self.origin)
        _week = State(initialValue: Self.offset(of: day))
    }

    /// Stays the same while the app runs, so that no week changes its number.
    private static let origin = Day.start(of: .now)

    private static func offset(of day: Date) -> Int {
        guard let first = Day.week(of: origin).first, let start = Day.week(of: day).first else { return 0 }
        return min(max(Day.days(from: first, to: start) / 7, reach.lowerBound), reach.upperBound)
    }

    var body: some View {
        let written = library.writtenDays
        HStack(spacing: 0) {
            if isWide { turn("上一週", "chevron.left", by: -1).padding(.leading, 10) }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Self.reach, id: \.self) { offset in
                        HStack(spacing: 4) {
                            ForEach(Day.week(of: origin, offset: offset), id: \.self) { date in
                                cell(date, isWritten: written.contains(date))
                            }
                        }
                        .padding(.horizontal, isWide ? 4 : 12)
                        .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $week)
            if isWide { turn("下一週", "chevron.right", by: 1).padding(.trailing, 10) }
        }
        // A week has to fit the width.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .frame(height: Self.height)
        .padding(.bottom, 8)
        .background { theme.editorBg.color }
        .onChange(of: day) { withAnimation(.glide) { week = Self.offset(of: day) } }
        .sensoryFeedback(.selection, trigger: day)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week")
    }

    private func turn(_ title: String, _ symbol: String, by step: Int) -> some View {
        Button {
            withAnimation(.glide) {
                week = min(max((week ?? 0) + step, Self.reach.lowerBound), Self.reach.upperBound)
            }
        } label: {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.textMuted.color)
                .frame(width: 32, height: 44)
                .contentShape(.rect.inset(by: -6))
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(title)
    }

    private func cell(_ date: Date, isWritten: Bool) -> some View {
        let isShown = Day.isSame(date, day)
        let isToday = Day.isSame(date, .now)
        let color = isShown || isToday ? theme.accent.text.color : theme.text.color
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 0))
        return Button { library.open(day: date) } label: {
            layout {
                Text(Day.weekday(of: date, .narrow)).interfaceFont(13, style: .footnote).foregroundStyle(theme.textMuted.color)
                Text(Day.number(of: date).formatted()).interfaceFont(17, bold: isShown).foregroundStyle(color)
                    .underline(isShown)
            }
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                if isWritten {
                    Circle().fill(theme.accent.fill.color).frame(width: 4, height: 4)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.94))
        .accessibilityLabel(Day.title(of: date))
        .accessibilityValue(isWritten ? "寫過" : "")
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}
