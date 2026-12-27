import SwiftUI

/// What floats at the bottom of a screen. It belongs to its screen and leaves together with it, which
/// the toolbar of the system does not always do.
struct FloatingBar<Leading: View, Trailing: View>: View {
    var maxWidth: CGFloat = 520
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    /// Space below for the home indicator. Known from the start, so that the bar does not jump.
    @State private var inset = UIWindow.current?.safeAreaInsets.bottom ?? 0
    @Environment(Desk.self) private var desk

    var body: some View {
        HStack {
            leading
            Spacer()
            trailing
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: maxWidth)
        .padding(.top, 34)
        // Lower than the safe area, but never at the very edge, which is that of the sheet in a wide window.
        .padding(.bottom, desk.isWide ? 8 : inset > 0 ? max(-12, 16 - inset) : 10)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { inset = $0 }
    }
}

extension UIWindow {
    static var current: UIWindow? {
        UIApplication.shared.connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }
}

/// Adds something to a note, as one of its tools: as tall as the bar on the other side.
struct InsertLabel: View {
    static let side: CGFloat = 48
    @Environment(\.theme) private var theme

    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(theme.accent.text.color)
            .frame(width: Self.side, height: Self.side)
            .floating(theme, .day)
            .contentShape(Leaf.day)
    }
}

/// The four places of the app as a floating glass capsule (icons only, no text) at the bottom left,
/// and the round glass plus button at the bottom right.
struct TabBar: View {
    /// What the screens above keep free for it at their end.
    static let height: CGFloat = 76

    @Environment(Library.self) private var library
    @Environment(Capture.self) private var capture
    @Environment(\.theme) private var theme
    @Namespace private var mark
    @Namespace private var glass
    /// Space below for the home indicator.
    @State private var inset: CGFloat = 0

    var body: some View {
        barContent
            .padding(.horizontal, 18)
            .frame(maxWidth: 520)
            .padding(.top, 28)
            .padding(.bottom, inset > 20 ? -8 : 10)
            .frame(maxWidth: .infinity)
            .background {
                LinearGradient(
                    colors: [theme.editorBg.color.opacity(0), theme.editorBg.color.opacity(0.92)],
                    startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { inset = $0 }
            .sensoryFeedback(.selection, trigger: library.tab)
    }

    @ViewBuilder
    private var barContent: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 12) {
                    capsule
                    Spacer(minLength: 0)
                    plusButton
                }
            }
        } else {
            HStack(spacing: 12) {
                capsule
                Spacer(minLength: 0)
                plusButton
            }
        }
    }

    private var capsule: some View {
        HStack(spacing: 2) {
            ForEach(Library.Tab.allCases, id: \.self, content: button)
        }
        .padding(4)
        .glassCapsule(theme)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .accessibilityIdentifier("tabs")
    }

    private var plusButton: some View {
        Button { capture.open() } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(theme.ink)
                .frame(width: 56, height: 56)
                .contentShape(.circle)
        }
        .glassCapsule(theme)
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel("新增")
        .accessibilityIdentifier("add")
    }

    private func button(_ tab: Library.Tab) -> some View {
        let isOn = library.tab == tab
        return Button { withAnimation(.glide) { library.go(to: tab) } } label: {
            Image(systemName: isOn ? tab.chosenSymbol : tab.symbol)
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(isOn ? theme.accent.text.color : theme.textMuted.color)
                .frame(width: 54, height: 48)
                .background {
                    if isOn {
                        Capsule().fill(theme.chosen).matchedGeometryEffect(id: "mark", in: mark)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The floating round glass plus button shown at the bottom right on wide screens (iPad).
struct FloatingPlusButton: View {
    @Environment(Capture.self) private var capture
    @Environment(\.theme) private var theme

    var body: some View {
        Button { capture.open() } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(theme.ink)
                .frame(width: 56, height: 56)
                .contentShape(.circle)
        }
        .glassCapsule(theme)
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel("新增")
        .accessibilityIdentifier("add")
        .padding(.trailing, 24)
        .padding(.bottom, 24)
    }
}

extension Library.Tab {
    var title: String {
        switch self {
        case .today: "今天"
        case .calendar: "日曆"
        case .tasks: "待辦"
        case .notes: "筆記"
        }
    }

    var chosenSymbol: String {
        switch self {
        case .today: "sun.max.fill"
        case .calendar: "calendar"
        case .tasks: "checkmark.circle.fill"
        case .notes: "note.text"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .calendar: "calendar"
        case .tasks: "checkmark.circle"
        case .notes: "note.text"
        }
    }
}

extension View {
    /// What scrolls below this bar fades out towards the end of the screen.
    func fadesOutBelow(_ theme: Theme) -> some View {
        background {
            LinearGradient(
                stops: [
                    .init(color: theme.editorBg.color.opacity(0), location: 0),
                    .init(color: theme.editorBg.color.opacity(0.94), location: 0.4),
                    .init(color: theme.editorBg.color, location: 1),
                ], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    /// Keeps the end of what scrolls clear of the tabs.
    func endsAboveTabs() -> some View { modifier(EndsAboveTabs()) }
}

private struct EndsAboveTabs: ViewModifier {
    @Environment(Desk.self) private var desk

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: desk.isWide ? 12 : TabBar.height)
        }
    }
}
