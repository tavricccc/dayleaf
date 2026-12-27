import SwiftUI

struct RootView: View {
    @Environment(Library.self) private var library
    @Environment(SyncService.self) private var sync
    @Environment(Appearance.self) private var appearance
    @Environment(Capture.self) private var capture
    @Environment(Desk.self) private var desk
    @Environment(History.self) private var history
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var phase
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// While the app is open, changes from other devices and agents arrive within a minute.
    private static let interval: Duration = .seconds(60)

    private var isWide: Bool { width == .regular && height == .regular }

    @Namespace private var captureGlass

    private var showsTabs: Bool {
        guard !isWide, library.document == nil, !library.isSearching, !library.isChoosing, !capture.isOpen
        else { return false }
        guard let state = library.current?.editor.state else { return true }
        return !state.isEditing && !state.isSelecting && !state.isFinding
    }

    var body: some View {
        let theme = appearance.theme(for: colorScheme, typeSize: typeSize)
        @Bindable var library = library
        @Bindable var desk = desk
        // The screens are the same ones in every width, so that nothing is lost when it changes.
        HStack(spacing: 0) {
            if desk.hasSidebar {
                Sidebar().transition(reduceMotion ? .opacity : .move(edge: .leading))
            }
            TabView(selection: $library.tab) {
                ForEach(Library.Tab.allCases, id: \.self) { tab in
                    TabScreens(tab: tab).toolbar(.hidden, for: .tabBar).tag(tab)
                }
            }
            .overlay(alignment: .leading) {
                if desk.hasSidebar {
                    Rectangle().fill(theme.line).frame(width: 1).ignoresSafeArea()
                }
            }
        }
        .background { theme.editorBg.color.ignoresSafeArea() }
        .background { JumpKeys(isOn: isWide) }
        .overlay { floatingControls }
        .overlay(alignment: .bottom) { NoticeView().padding(.leading, desk.sidebarWidth) }
        .onChange(of: isWide, initial: true) { (desk.isWide, library.stacksNotes) = (isWide, isWide) }
        .onChange(of: library.document?.isTypst == true, initial: true) { desk.hasTypst = $1 }
        .onChange(of: typeSize.isAccessibilitySize, initial: true) { desk.hasLargeText = $1 }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { desk.width = $0 }
        .onChange(of: library.place) { history.arrive() }
        .sheet(item: $desk.sheet) { sheet in
            switch sheet {
            case .settings: SettingsView()
            case .trash: TrashView()
            }
        }
        .environment(\.theme, theme)
        .interfaceFont(16)
        .tint(theme.ink)
        .onOpenURL { library.open(file: $0) }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            library.followToday()
        }
        .task(id: phase) {
            guard phase == .active else { return }
            await library.reload()
            while !Task.isCancelled {
                await sync.sync()
                try? await Task.sleep(for: Self.interval)
            }
        }
        .onChange(of: phase) {
            guard phase == .background else { return }
            library.save()
            library.remember()
            Task { await sync.sync() }
        }
    }

    @ViewBuilder
    private var floatingControls: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 12) { controls }
        } else {
            controls
        }
    }

    private var controls: some View {
        ZStack(alignment: .bottom) {
            tabs
            CapturePanel(glass: captureGlass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(reduceMotion ? nil : .quick, value: capture.isOpen)
    }

    private var tabs: some View {
        ZStack(alignment: .bottomTrailing) {
            if showsTabs {
                TabBar(glass: captureGlass).transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            } else if isWide, library.document == nil, !capture.isOpen {
                FloatingPlusButton(glass: captureGlass)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: isWide ? .trailing : .center)
        .animation(.glide, value: showsTabs)
        .ignoresSafeArea(.keyboard)
    }
}
