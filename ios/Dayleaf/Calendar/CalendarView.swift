import SwiftUI

/// One date selector shared by the home tab and the diary folder.
struct CalendarView<Buttons: View>: View {
    let day: Date
    var inFolder = false
    @ViewBuilder let buttons: Buttons
    @Environment(Library.self) private var library
    @Environment(Desk.self) private var desk
    @Environment(\.theme) private var theme
    @Environment(\.verticalSizeClass) private var height
    @State private var expanded = false
    @State private var month: Date?

    private var shown: Date { expanded ? month ?? day : day }

    var body: some View {
        let facts = MonthFacts(library)
        VStack(spacing: 0) {
            ScreenHead {
                Button { expand(!expanded) } label: {
                    HStack(spacing: 5) {
                        if expanded {
                            HeadNumber(number: Day.month(of: shown), order: Day.months(from: .now, to: shown),
                                       name: "月", detail: Day.year(of: shown))
                        } else {
                            HeadNumber(number: Day.number(of: day), order: Int(day.timeIntervalSinceReferenceDate / 3600),
                                       name: Day.monthName(of: day), detail: Day.weekday(of: day))
                        }
                        Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.footnote)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(expanded ? "收合月曆" : "展開月曆")
            } buttons: {
                if !Day.isSame(day, .now) || expanded {
                    Button { choose(.now) } label: { Chip(title: "今天", isOn: true) }
                        .buttonStyle(PressStyle(scale: 0.94))
                        .accessibilityLabel("回到今天")
                }
                if expanded || desk.isWide {
                    HeadButton(expanded ? "上個月" : "上一週", "chevron.left") { turn(-1) }
                    HeadButton(expanded ? "下個月" : "下一週", "chevron.right") { turn(1) }
                }
                if !expanded { buttons }
            }
            VStack(spacing: 0) {
                if expanded {
                    weekdays
                    ScrollView {
                        MonthGrid(month: shown, facts: facts, chosen: day, tap: choose)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(MonthGrid.height(weeks: Day.weeks(ofMonth: shown).count),
                                       height == .compact ? 140 : 312))
                    .id(shown)
                } else {
                    WeekStrip(day: day, facts: facts)
                }
                Button { expand(!expanded) } label: {
                    Capsule().fill(theme.textDim.color.opacity(0.45)).frame(width: 32, height: 4)
                        .frame(maxWidth: .infinity).frame(height: 22).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "收合月曆" : "展開月曆")
            }
            .contentShape(.rect)
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
                let delta = value.translation
                if abs(delta.width) > abs(delta.height) {
                    turn(delta.width < 0 ? 1 : -1)
                } else if height != .compact || !expanded {
                    expand(delta.height > 0)
                }
            })
            .accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
            if !inFolder {
                Picker("主頁內容", selection: Binding(get: { library.showsDiary }, set: { visible in
                    expand(false)
                    library.setDiaryVisible(visible)
                })) {
                    Text("待辦").tag(false)
                    Text("日記").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, PageMetrics.padding)
                .padding(.bottom, 10)
            }
        }
        .background(theme.editorBg.color)
        .onChange(of: library.returns) { expand(false) }
    }

    private var weekdays: some View {
        HStack(spacing: MonthGrid.spacing) {
            ForEach(Day.week(of: .now), id: \.self) { day in
                Text(Day.weekday(of: day, .narrow)).interfaceFont(13, style: .footnote)
                    .foregroundStyle(theme.textMuted.color)
                    .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, MonthGrid.margin)
        .padding(.bottom, 8)
        .accessibilityHidden(true)
    }

    private func expand(_ value: Bool) {
        withAnimation(.quick) {
            month = nil
            expanded = value
        }
    }

    private func choose(_ date: Date) {
        if library.show(day: date) { expand(false) }
    }

    private func turn(_ step: Int) {
        if expanded { month = Day.addingMonths(step, to: shown) }
        else { choose(Day.adding(step * 7, to: day)) }
    }
}

/// What there is to say about the days, gathered once for all of them.
struct MonthFacts {
    private var counts: [Date: Int] = [:]
    let written: Set<Date>
    /// How much the diary of each day holds.
    let characters: [Date: Int]

    @MainActor
    init(_ library: Library) {
        (written, characters) = (library.writtenDays, library.diaryLengths)
        let today = Day.start(of: .now)
        for todo in library.todos where !todo.isDone {
            guard let day = todo.day else { continue }
            let due = Day.start(of: day)
            counts[due, default: 0] += 1
            if due < today { counts[today, default: 0] += 1 }
        }
    }

    func open(on day: Date) -> Int { counts[day, default: 0] }

    /// Width of the 2 pt line below a day number in the calendar.
    func barWidth(for day: Date) -> CGFloat? {
        let count = characters[day] ?? 0
        return count > 0 ? 5 + 19 * sqrt(min(CGFloat(count), 800) / 800) : nil
    }
}

private struct MonthGrid: View {
    static let spacing: CGFloat = 0
    static let margin: CGFloat = 12
    private static let cell: CGFloat = 52

    static func height(weeks: Int) -> CGFloat { CGFloat(weeks) * cell }

    let month: Date
    let facts: MonthFacts
    let chosen: Date
    let tap: (Date) -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Day.weeks(ofMonth: month), id: \.first) { week in
                HStack(spacing: 0) { ForEach(week, id: \.self, content: cell) }
                    .frame(height: Self.cell)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, Self.margin)
        .accessibilityIdentifier("month")
    }

    private func cell(_ day: Date) -> some View {
        let isChosen = Day.isSame(chosen, day)
        let isWritten = facts.written.contains(day)
        let bar = facts.barWidth(for: day)
        let open = facts.open(on: day)
        let inMonth = Day.startOfMonth(of: day) == Day.startOfMonth(of: month)
        return Button { tap(day) } label: {
            number(of: day, isCurrent: isChosen, bar: bar)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isChosen ? theme.chosen : Color.clear, in: Circle())
                .overlay(alignment: .topTrailing) {
                    if open > 0 {
                        Circle().fill(theme.accent.fill.color)
                            .frame(width: 4.5, height: 4.5)
                            .padding(.top, 10)
                            .padding(.trailing, 8)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .opacity(inMonth ? 1 : 0.35)
        .accessibilityLabel(Day.title(of: day))
        .accessibilityValue([isWritten ? "寫過" : nil, open > 0 ? "\(open) 件待辦" : nil].compactMap { $0 }.joined(separator: "，"))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func number(of day: Date, isCurrent: Bool, bar: CGFloat?) -> some View {
        VStack(spacing: 3) {
            Text(Day.number(of: day).formatted())
                .font(.system(size: 16, weight: isCurrent ? .medium : .light))
                .monospacedDigit()
                .foregroundStyle(isCurrent ? theme.accent.text.color : theme.text.color)
            if let bar {
                Capsule()
                    .fill(isCurrent ? theme.accent.fill.color : theme.accent.quiet.color)
                    .frame(width: bar, height: 2)
            } else {
                Color.clear.frame(width: 5, height: 2)
            }
        }
    }
}
