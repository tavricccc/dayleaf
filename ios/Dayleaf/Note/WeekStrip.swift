import SwiftUI

/// The rhythm of the month: one thin vertical line per day, whose height reflects how much was written.
/// Replaces the old week strip. Supports tap, horizontal drag with selection haptics, and VoiceOver adjust.
struct WeekStrip: View {
    static let height: CGFloat = 60

    let day: Date
    let isWide: Bool
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme
    @State private var draggedDay: Date?

    /// Pure formula from `docs/design/README.md`:
    /// `5 + 33 * sqrt(min(characters, 800) / 800)` when written, `2` when empty.
    static func lineHeight(characters: Int) -> CGFloat {
        guard characters > 0 else { return 2 }
        let ratio = min(Double(characters), 800.0) / 800.0
        return CGFloat(5.0 + 33.0 * sqrt(ratio))
    }

    private var daysInMonth: [Date] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: day),
              let range = calendar.range(of: .day, in: .month, for: day) else {
            return [Day.start(of: day)]
        }
        return range.compactMap { offset in
            calendar.date(byAdding: .day, value: offset - 1, to: interval.start)
        }.map(Day.start(of:))
    }

    /// How many tasks are open on each day. What is late waits for today.
    private var open: [Date: Int] {
        let today = Day.start(of: .now)
        var count: [Date: Int] = [:]
        for todo in library.todos where !todo.isDone {
            if let day = todo.day { count[max(Day.start(of: day), today), default: 0] += 1 }
        }
        return count
    }

    private var activeDay: Date { draggedDay ?? day }

    var body: some View {
        let days = daysInMonth
        let written = library.writtenDays
        let openTasks = open
        let current = Day.start(of: activeDay)

        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let count = max(1, days.count)
            let step = width / CGFloat(count)

            HStack(spacing: 0) {
                ForEach(days, id: \.self) { date in
                    let isShown = Day.isSame(date, current)
                    let isWritten = written.contains(date)
                    let hasTasks = (openTasks[date] ?? 0) > 0
                    let barHeight: CGFloat = isShown ? 44 : Self.lineHeight(characters: isWritten ? 240 : 0)
                    let barColor: Color = isShown
                        ? theme.accent.fill.color
                        : isWritten ? theme.accent.soft.color : theme.textDim.color.opacity(0.6)

                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        Capsule()
                            .fill(barColor)
                            .frame(width: isShown ? 2.5 : 2, height: barHeight)
                        Circle()
                            .fill(hasTasks ? (isShown ? theme.accent.fill.color : theme.textMuted.color) : .clear)
                            .frame(width: 3, height: 3)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(.rect)
                }
            }
            .contentShape(.rect)
            .gesture(
                SpatialTapGesture()
                    .onEnded { value in
                        let index = min(max(Int(value.location.x / step), 0), days.count - 1)
                        let picked = days[index]
                        if !Day.isSame(picked, day) {
                            library.open(day: picked)
                        }
                    }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        let index = min(max(Int(value.location.x / step), 0), days.count - 1)
                        let picked = days[index]
                        if draggedDay == nil || !Day.isSame(draggedDay!, picked) {
                            draggedDay = picked
                        }
                    }
                    .onEnded { _ in
                        if let picked = draggedDay {
                            draggedDay = nil
                            if !Day.isSame(picked, day) {
                                library.open(day: picked)
                            }
                        }
                    }
            )
        }
        .frame(height: Self.height)
        .padding(.horizontal, isWide ? 24 : 20)
        .padding(.bottom, 6)
        .background { theme.editorBg.color }
        .sensoryFeedback(.selection, trigger: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("本月節奏")
        .accessibilityValue(Day.title(of: current))
        .accessibilityAdjustableAction { direction in
            let delta = direction == .increment ? 1 : -1
            if let next = Calendar.current.date(byAdding: .day, value: delta, to: day) {
                library.open(day: next)
            }
        }
        .accessibilityIdentifier("week")
    }
}
