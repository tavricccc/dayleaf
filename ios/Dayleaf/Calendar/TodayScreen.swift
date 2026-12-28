import SwiftUI

/// The first place of the app: the diary of today, or of another day of the week above it.
struct TodayScreen: View {
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            theme.editorBg.color.ignoresSafeArea()
            if let diary = library.diary { NoteScreen(document: diary, day: library.day) }
        }
        .onAppear { library.showDay() }
        .onDisappear { library.putAwayDiary() }
    }
}

/// The date of the day on screen; a tap goes to any other one.
struct DayTitle: View {
    let day: Date
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme
    @Environment(\.theme) private var theme
    @Binding var month: Date?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                library.current?.editor.textView.resignFirstResponder()
                withAnimation(.quick) { month = month == nil ? Day.startOfMonth(of: day) : nil }
            } label: {
                HStack(spacing: 5) {
                    ViewThatFits(in: .horizontal) {
                        HeadTitle(name: Day.name(of: day), detail: Day.weekday(of: day))
                            .fixedSize(horizontal: true, vertical: false)
                        HeadTitle(name: Day.name(of: day))
                            .fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Day.year(of: day)).interfaceFont(12, style: .caption)
                            Text(Day.name(of: day, now: day)).interfaceFont(18, bold: true)
                        }
                        .foregroundStyle(theme.text.color)
                    }
                    Image(systemName: "chevron.down").font(.caption)
                        .rotationEffect(.degrees(month == nil ? 0 : 180))
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(PressStyle(scale: 0.98))
            .accessibilityLabel(Day.title(of: day))
            .accessibilityHint(month == nil ? "展開月曆" : "收合月曆")
            .accessibilityIdentifier("day")
            if !Day.isSame(day, .now) || month != nil {
                Button { month = nil; library.open(day: .now) } label: { Chip(title: "今天", isOn: true) }
                    .buttonStyle(PressStyle(scale: 0.94))
                    .accessibilityLabel("回到今天")
                    .transition(.opacity)
            }
        }
        .animation(.quick, value: Day.isSame(day, .now))
    }
}
