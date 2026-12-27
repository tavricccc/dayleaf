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

extension ScreenHead where Title == HeadTitle {
    init(_ name: String, detail: String = "", @ViewBuilder buttons: () -> Buttons) {
        self.init(title: { HeadTitle(name: name, detail: detail) }, buttons: buttons)
    }
}

struct HeadTitle: View {
    let name: String
    var detail = ""
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Text(name)
                .font(.system(size: 76, weight: .light, design: .default))
                .monospacedDigit()
                .tracking(-3.4)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(theme.text.color)
            if !detail.isEmpty {
                let parts = detail.split(separator: " ", maxSplits: 1).map(String.init)
                VStack(alignment: .leading, spacing: 1) {
                    Text(parts[0])
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(theme.text.color)
                    if parts.count > 1 {
                        Text(parts[1])
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(theme.textMuted.color)
                    }
                }
                .padding(.bottom, 10)
            }
        }
        .accessibilityElement(children: .combine)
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
