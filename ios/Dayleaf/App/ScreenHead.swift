import SwiftUI

/// The title of the first screen of a tab and what can be done there. It stays while the rest scrolls.
struct ScreenHead<Title: View, Buttons: View>: View {
    @ViewBuilder let title: Title
    @ViewBuilder let buttons: Buttons
    @Environment(Desk.self) private var desk
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            if desk.isWide, !desk.showsSidebar {
                HeadButton("顯示側邊欄", "sidebar.leading") { desk.toggleSidebar() }.padding(.trailing, 6)
            }
            title.lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 12)
            buttons
        }
        // The title and the symbols end where the text below does.
        .padding(.leading, PageMetrics.padding)
        .padding(.trailing, 10)
        .frame(minHeight: 56)
        // There is room for a large title, but not for a huge one.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background { theme.editorBg.color.ignoresSafeArea(edges: .top) }
    }
}

/// The large number of a place, with two short lines at its foot. Its digits roll when it changes.
struct HeadNumber: View {
    let number: Int
    /// Tells which way the digits roll, where the number starts again from 1.
    var order: Int?
    let name: String
    var detail = ""
    var isLate = false
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
            Text(number, format: .number.grouping(.never))
                .font(.system(size: 76, weight: .light))
                .monospacedDigit()
                .tracking(-3.4)
                .foregroundStyle(theme.text.color)
                .contentTransition(.numericText(value: Double(order ?? number)))
                .animation(reduceMotion ? nil : .snappy(duration: 0.45), value: order ?? number)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).foregroundStyle(theme.text.color)
                if !detail.isEmpty {
                    Text(detail).foregroundStyle(isLate ? theme.late.color : theme.textMuted.color)
                }
            }
            .font(.system(size: 16))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// What stands in place of the number while things are being chosen.
struct HeadTitle: View {
    let name: String
    @Environment(\.theme) private var theme

    var body: some View {
        Text(name)
            .font(.system(size: 26))
            .foregroundStyle(theme.text.color)
            .contentTransition(.numericText())
            .accessibilityAddTraits(.isHeader)
    }
}

/// The search and the settings, where there is no sidebar that has them.
struct PlaceButtons: View {
    @Environment(Library.self) private var library
    @Environment(Desk.self) private var desk

    var body: some View {
        if !desk.hasSidebar {
            HeadButton("搜尋", "magnifyingglass") { library.search() }
            HeadButton("設定", "slider.horizontal.3") { desk.sheet = .settings }
        }
    }
}
