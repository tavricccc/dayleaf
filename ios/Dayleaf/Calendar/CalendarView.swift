import SwiftUI

/// The expanded week. Browsing months leaves the open diary untouched until a date is picked.
struct CalendarView: View {
    let day: Date
    let month: Date
    let show: (Date?) -> Void
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HeadButton("上個月", "chevron.left") { turn(-1) }
                Spacer()
                Text("\(Day.year(of: month)) 年 \(Day.monthName(of: month))").interfaceFont(16)
                Spacer()
                HeadButton("下個月", "chevron.right") { turn(1) }
            }
            HStack(spacing: 0) {
                ForEach(Day.week(of: month), id: \.self) { date in
                    Text(Day.weekday(of: date, .narrow)).interfaceFont(13, style: .footnote)
                        .foregroundStyle(theme.textMuted.color).frame(maxWidth: .infinity)
                }
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Day.weeks(ofMonth: month), id: \.first) { week in
                        HStack(spacing: 0) { ForEach(week, id: \.self, content: cell) }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: CGFloat(Day.weeks(ofMonth: month).count) * 44)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: PageMetrics.widest)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .background(theme.editorBg.color)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("month")
    }

    private func turn(_ step: Int) {
        withAnimation(.quick) { show(Day.addingMonths(step, to: month)) }
    }

    private func cell(_ date: Date) -> some View {
        let chosen = Day.isSame(date, day)
        let written = library.writtenDays.contains(date)
        return Button {
            library.open(day: date)
            withAnimation(.quick) { show(nil) }
        } label: {
            Text(Day.number(of: date).formatted()).interfaceFont(17, bold: chosen)
                .underline(chosen)
                .foregroundStyle(chosen || Day.isSame(date, .now) ? theme.accent.text.color : theme.text.color)
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay(alignment: .bottom) {
                    if written { Circle().fill(theme.accent.fill.color).frame(width: 4, height: 4).padding(.bottom, 3) }
                }
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .opacity(Day.startOfMonth(of: date) == month ? 1 : 0.45)
        .accessibilityLabel(Day.title(of: date))
        .accessibilityValue(written ? "寫過" : "")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
