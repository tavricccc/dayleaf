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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState(resetTransaction: Transaction(animation: .quick)) private var drag = CGSize.zero
    private var row: CGFloat { height == .compact ? 32 : 52 }
    private var travel: CGFloat { CGFloat(Day.weeks(ofMonth: shown).count - 1) * row }
    private var progress: CGFloat { min(1, max(0, (expanded ? 1 : 0) + drag.height / travel)) }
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
                weekdays
                pages(facts)
                Button { expand(!expanded) } label: {
                    Capsule().fill(theme.textDim.color.opacity(0.45)).frame(width: 32, height: 4)
                        .frame(maxWidth: .infinity).frame(height: 22).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "收合月曆" : "展開月曆")
            }
            .contentShape(.rect)
            .simultaneousGesture(swipe)
            .accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
            if !inFolder {
                Picker("主頁內容", selection: Binding(get: { library.showsDiary }, set: { visible in
                    expand(false)
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) { library.setDiaryVisible(visible) }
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
        HStack(spacing: 0) {
            ForEach(Day.week(of: .now), id: \.self) { day in
                Text(Day.weekday(of: day, .narrow)).interfaceFont(13, style: .footnote)
                    .foregroundStyle(theme.textMuted.color)
                    .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 12)
        .padding(.bottom, 2)
        .accessibilityHidden(true)
    }

    // Keep the selected row in the same grid as its neighbours throughout the drag.
    private func pages(_ facts: MonthFacts) -> some View {
        let anchor = Day.start(of: shown)
        let dates = (-1...1).map { step in
            if step == 0 { return anchor }
            if !expanded { return Day.adding(7 * step, to: anchor) }
            let adjacent = Day.addingMonths(step, to: anchor)
            return Day.startOfMonth(of: day) == adjacent ? day : adjacent
        }
        let fraction = progress
        let cell = 40 + (row - 40) * fraction
        return GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .topLeading) {
                ForEach(dates, id: \.self) { date in
                    let index = dates.firstIndex(of: date) ?? 1
                    let weeks = Day.weeks(ofMonth: date)
                    let focus = weeks.firstIndex { week in week.contains(date) } ?? 0
                    VStack(spacing: 0) {
                        ForEach(weeks, id: \.first) { week in
                            WeekStrip(dates: week, day: day, month: date, fraction: fraction, facts: facts, tap: choose)
                                .frame(height: cell)
                                .accessibilityHidden(!expanded && !week.contains(date))
                        }
                    }
                    .frame(width: width)
                    .offset(x: CGFloat(index - 1) * width + min(width, max(-width, drag.width)),
                            y: -CGFloat(focus) * cell * (1 - fraction))
                    .allowsHitTesting(index == 1)
                    .accessibilityHidden(index != 1)
                    .transition(.identity)
                }
            }
        }
        .frame(height: cell + travel * fraction)
        .clipped()
        .contentShape(.rect)
        .sensoryFeedback(.selection, trigger: day)
        .accessibilityIdentifier(expanded ? "month" : "week")
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 9, coordinateSpace: .global)
            .updating($drag) { value, state, _ in
                let delta = value.translation
                let horizontal = state == .zero ? abs(delta.width) > abs(delta.height) : state.width != 0
                state = horizontal ? CGSize(width: delta.width, height: 0) : CGSize(width: 0, height: delta.height)
            }
            .onEnded { value in
                let end = value.predictedEndTranslation
                if drag.width != 0 || (drag == .zero && abs(value.translation.width) > abs(value.translation.height)) {
                    if abs(end.width) > 65 { turn(end.width < 0 ? 1 : -1) }
                } else if abs(end.height) > travel * 0.34 {
                    expand(end.height > 0)
                }
            }
    }

    private func expand(_ value: Bool) {
        withAnimation(reduceMotion ? nil : .quick) {
            month = nil
            expanded = value
        }
    }

    private func choose(_ date: Date) {
        if library.show(day: date) { expand(false) }
    }

    private func turn(_ step: Int) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
            if expanded {
                let next = Day.addingMonths(step, to: shown)
                month = next == Day.startOfMonth(of: day) ? nil : next
            }
            else { _ = library.show(day: Day.adding(step * 7, to: day)) }
        }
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
