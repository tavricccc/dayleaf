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
                        HeadTitle(name: Day.monthName(of: shown), detail: Day.year(of: shown))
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
                    ScrollView {
                        MonthGrid(month: shown, facts: facts, chosen: day, tap: choose)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(CGFloat(Day.weeks(ofMonth: shown).count) * 48 + 26,
                                       height == .compact ? 150 : 314))
                    .id(shown)
                } else {
                    WeekStrip(day: day, isWide: desk.isWide, facts: facts)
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

struct MonthFacts {
    let written: Set<Date>
    private var counts: [Date: Int] = [:]

    @MainActor init(_ library: Library) {
        written = library.writtenDays
        let today = Day.start(of: .now)
        for todo in library.todos where !todo.isDone {
            guard let due = todo.day.map({ Day.start(of: $0) }) else { continue }
            counts[due, default: 0] += 1
            if due < today { counts[today, default: 0] += 1 }
        }
    }

    func open(on day: Date) -> Int { counts[day, default: 0] }
}

private struct MonthGrid: View {
    let month: Date
    let facts: MonthFacts
    let chosen: Date
    let tap: (Date) -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(Day.week(of: month), id: \.self) { date in
                    Text(Day.weekday(of: date, .narrow)).interfaceFont(13, style: .footnote)
                        .foregroundStyle(theme.textMuted.color).frame(maxWidth: .infinity)
                }
            }
            .frame(height: 22)
            .accessibilityHidden(true)
            ForEach(Day.weeks(ofMonth: month), id: \.first) { week in
                HStack(spacing: 4) { ForEach(week, id: \.self, content: cell) }
                    .frame(height: 44)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 12)
        .accessibilityIdentifier("month")
    }

    private func cell(_ day: Date) -> some View {
        let isToday = Day.isSame(day, .now)
        let isChosen = Day.isSame(chosen, day)
        let isWritten = facts.written.contains(day)
        let open = facts.open(on: day)
        return Button { tap(day) } label: {
            number(of: day, isToday: isToday)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    if open > 0 {
                        Circle().fill(theme.accent.fill.color).frame(width: 5, height: 5).padding(.bottom, 3)
                    }
                }
            .background(isWritten ? theme.accent.soft.color : theme.panel, in: Leaf.day)
            .overlay { if isChosen { Leaf.day.strokeBorder(theme.accent.fill.color, lineWidth: 2) } }
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .contentShape(.hoverEffect, Leaf.day)
        .hoverEffect(.highlight)
        .opacity(Day.startOfMonth(of: day) == Day.startOfMonth(of: month) ? 1 : 0.45)
        .accessibilityLabel(Day.title(of: day))
        .accessibilityValue([isWritten ? "寫過" : nil, open > 0 ? "\(open) 件待辦" : nil].compactMap { $0 }.joined(separator: "，"))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func number(of day: Date, isToday: Bool) -> some View {
        Text(Day.number(of: day).formatted()).interfaceFont(16, bold: true)
            .foregroundStyle(isToday ? theme.accent.onFill.color : theme.text.color)
            .padding(.horizontal, 5)
            .frame(minWidth: 27, minHeight: 25)
            .background { if isToday { Leaf.small.fill(theme.accent.fill.color) } }
    }
}
