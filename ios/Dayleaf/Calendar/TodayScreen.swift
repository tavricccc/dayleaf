import SwiftUI

/// The home tab keeps the selected day when switching between tasks and the diary.
struct TodayScreen: View {
    @Environment(Library.self) private var library
    @Environment(Capture.self) private var capture
    @Environment(\.theme) private var theme

    var body: some View {
        Group {
            if library.showsDiary, let diary = library.diary {
                NoteScreen(document: diary, day: library.day)
            } else {
                VStack(spacing: 0) {
                    CalendarView(day: library.day) { PlaceButtons() }
                    ScrollView {
                        DayPanel(day: library.day)
                            .padding(.horizontal, 10)
                            .padding(.bottom, 16)
                            .column(.center)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        if !capture.isOpen { EntryDock(day: library.day) }
                    }
                }
            }
        }
        .background { theme.editorBg.color.ignoresSafeArea() }
        .onAppear { library.showDay() }
        .onDisappear { library.putAwayDiary() }
    }
}
