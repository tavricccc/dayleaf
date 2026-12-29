import SwiftUI

/// A month of days, one leaf each. Where there is room they say what is in them and open at once; on a
/// phone the chosen day is summed up below.
struct CalendarView: View {
    @Environment(Library.self) private var library
    @Environment(Desk.self) private var desk
    @Environment(\.theme) private var theme
    @State private var month: Int? = 0
    private var chosen: Date { library.calendarDay }
    /// The room that is kept free below the month where it fills the screen.
    @State private var below: CGFloat = 0

    /// Stays the same while the app runs, so that no month changes its number.
    private static let origin = Day.startOfMonth(of: .now)
    private static let reach = -240...60

    private static func date(of month: Int) -> Date { Day.addingMonths(month, to: origin) }

    private var shown: Date { Self.date(of: month ?? 0) }

    var body: some View {
        let facts = MonthFacts(library)
        VStack(spacing: 0) {
            head
            weekdays
            if desk.isWide {
                months(facts, height: nil)
                    .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { below = $0 }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        months(facts, height: MonthGrid.height(weeks: Day.weeks(ofMonth: shown).count))
                        DaySummary(day: chosen, facts: facts)
                    }
                    .padding(.bottom, 16)
                    .column()
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        // Nothing is written here; a keyboard that is still leaving would squeeze the month.
        .ignoresSafeArea(.keyboard)
        .background { theme.editorBg.color.ignoresSafeArea() }
        .endsAboveTabs()
        .onChange(of: library.returns) { if library.tab == .calendar { choose(.now) } }
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private var head: some View {
        ScreenHead {
            HeadNumber(
                number: Day.month(of: shown), order: Day.months(from: .now, to: shown), name: "月",
                detail: Day.year(of: shown))
        } buttons: {
            if month != Self.offset(of: .now) {
                Button { choose(.now) } label: { Chip(title: "今天", isOn: true) }
                    .buttonStyle(PressStyle(scale: 0.94))
                    .accessibilityLabel("回到今天")
                    .padding(.trailing, 6)
                    .transition(.opacity)
            }
            HeadButton("上個月", "chevron.left") { turn(by: -1) }
            HeadButton("下個月", "chevron.right") { turn(by: 1) }
        }
        .animation(.quick, value: month)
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
        .frame(maxWidth: desk.isWide ? .infinity : PageMetrics.widest)
        .accessibilityHidden(true)
    }

    /// `height` is `nil` where a month fills the screen.
    private func months(_ facts: MonthFacts, height: CGFloat?) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 0) {
                ForEach(Self.reach, id: \.self) { month in
                    MonthGrid(month: Self.date(of: month), facts: facts, chosen: desk.isWide ? nil : chosen) { day in
                        if desk.isWide || Day.isSame(day, chosen) { library.open(day: day) } else { choose(day) }
                    }
                    .containerRelativeFrame(height == nil ? [.horizontal, .vertical] : .horizontal) { length, axis in
                        axis == .vertical ? max(length - below, 0) : length
                    }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $month)
        .frame(height: height)
        .animation(.glide, value: height)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("month")
    }

    private func turn(by step: Int) { show(month: (month ?? 0) + step) }

    private func show(month target: Int) {
        withAnimation(.glide) { month = min(max(target, Self.reach.lowerBound), Self.reach.upperBound) }
    }

    private func choose(_ day: Date) {
        withAnimation(.quick) { library.calendarDay = Day.start(of: day) }
        if month != Self.offset(of: day) { show(month: Self.offset(of: day)) }
    }

    private static func offset(of day: Date) -> Int { Day.months(from: origin, to: day) }
}

/// What there is to say about the days, gathered once for all of them.
struct MonthFacts {
    /// How the diary of a day begins.
    private(set) var excerpts: [Date: String] = [:]
    private(set) var todos: [Date: [Todo]] = [:]
    let written: Set<Date>
    /// How much the diary of each day holds.
    let characters: [Date: Int]

    @MainActor
    init(_ library: Library) {
        (written, characters) = (library.writtenDays, library.diaryLengths)
        for note in library.notes {
            if let day = Day.date(of: note.id) {
                excerpts[day] = note.excerpt.replacing("\n", with: " ")
            }
        }
        for todo in library.todos {
            if let day = todo.day { todos[Day.start(of: day), default: []].append(todo) }
        }
        // What is still open comes first.
        todos = todos.mapValues { $0.filter { !$0.isDone } + $0.filter(\.isDone) }
    }

    func open(on day: Date) -> Int { todos[day, default: []].count(where: { !$0.isDone }) }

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
    /// The day that is summed up below; `nil` where the rows say it all.
    let chosen: Date?
    let tap: (Date) -> Void
    @Environment(\.theme) private var theme

    private var isWide: Bool { chosen == nil }

    var body: some View {
        let weeks = Day.weeks(ofMonth: month)
        VStack(spacing: 0) {
            ForEach(Array(weeks.enumerated()), id: \.element.first) { index, week in
                VStack(spacing: 0) {
                    if isWide && index > 0 {
                        Rectangle().fill(theme.line).frame(height: 1)
                    }
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self, content: cell)
                    }
                    .frame(height: isWide ? nil : Self.cell)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, Self.margin)
        .padding(.bottom, isWide ? 6 : 0)
    }

    private func cell(_ day: Date) -> some View {
        let isToday = Day.isSame(day, .now)
        let isChosen = chosen.map { Day.isSame($0, day) } == true
        let isCurrent = isWide ? isToday : isChosen
        let isWritten = facts.written.contains(day)
        let bar = facts.barWidth(for: day)
        let open = facts.open(on: day)
        let inMonth = Day.startOfMonth(of: day) == Day.startOfMonth(of: month)
        return Button { tap(day) } label: {
            Group {
                if isWide {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .top, spacing: 4) {
                            number(of: day, isCurrent: isCurrent, bar: bar)
                            if open > 0 {
                                Circle().fill(theme.accent.fill.color)
                                    .frame(width: 4.5, height: 4.5)
                                    .padding(.top, 3)
                            }
                            Spacer(minLength: 0)
                        }
                        contents(of: day)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .clipped()
                } else {
                    number(of: day, isCurrent: isCurrent, bar: bar)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .topTrailing) {
                            if open > 0 {
                                Circle().fill(theme.accent.fill.color)
                                    .frame(width: 4.5, height: 4.5)
                                    .padding(.top, 10)
                                    .padding(.trailing, 8)
                            }
                        }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .opacity(inMonth ? 1 : 0.35)
        .accessibilityLabel(Day.title(of: day))
        .accessibilityValue([isWritten ? "寫過" : nil, open > 0 ? "\(open) 件待辦" : nil].compactMap { $0 }.joined(separator: "，"))
        .accessibilityHint(isWide || isChosen ? "打開這一天" : "")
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

    @ViewBuilder private func contents(of day: Date) -> some View {
        if let excerpt = facts.excerpts[day], !excerpt.isEmpty {
            Text(excerpt).lineLimit(2).interfaceFont(12, style: .footnote).foregroundStyle(theme.textMuted.color)
                .multilineTextAlignment(.leading)
        }
        ForEach(facts.todos[day, default: []].prefix(2)) { todo in
            HStack(spacing: 5) {
                Circle().fill(todo.isDone ? theme.accent.fill.color : theme.textDim.color)
                    .frame(width: 5, height: 5)
                Text(todo.text).lineLimit(1).interfaceFont(12, style: .footnote)
                    .foregroundStyle(todo.isDone ? theme.textMuted.color : theme.text.color)
            }
        }
    }
}

/// The day chosen in the month: how its diary begins, and its tasks, under a hairline without a date title.
private struct DaySummary: View {
    let day: Date
    let facts: MonthFacts
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    var body: some View {
        let excerpt = facts.excerpts[day] ?? library.thoughts(on: day).map(\.plainText).joined(separator: " ")
        VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(theme.line).frame(height: 1)
                .padding(.horizontal, PageMetrics.padding)
            Button { library.open(day: day) } label: {
                Text(excerpt.isEmpty ? "還沒寫日記" : excerpt).lineLimit(2)
                    .interfaceFont(14, style: .subheadline)
                    .foregroundStyle(excerpt.isEmpty ? theme.textMuted.color : theme.text.color)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .padding(.horizontal, TodoRow.boxEdge)
                    .contentShape(.rect)
            }
            .buttonStyle(PressStyle(scale: 0.985))
            .accessibilityLabel("\(Day.title(of: day))，\(excerpt.isEmpty ? "還沒寫日記" : excerpt)")
            .accessibilityHint("打開這一天")
            .accessibilityIdentifier("daySummary")
            DayTodos(day: day)
        }
        .padding(.horizontal, 10)
    }
}
