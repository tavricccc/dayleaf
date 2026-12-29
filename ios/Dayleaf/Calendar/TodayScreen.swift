import SwiftUI

/// The home tab keeps the selected day when switching between tasks and the diary.
struct TodayScreen: View {
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            if let diary = library.diary {
                NoteScreen(document: diary, day: library.day)
            }
        }
        .background { theme.editorBg.color.ignoresSafeArea() }
        .onAppear { library.showDay() }
        .onDisappear { library.putAwayDiary() }
    }
}
