import SwiftUI

/// The open tasks of all notes by when they are due, and below them those that are done. The tags on
/// top narrow them down.
struct TasksView: View {
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme

    @State private var tag: String?
    /// Ticked off here; they stay where they are until one comes back to this screen.
    @State private var ticked: Set<String> = []
    @AppStorage("showsDoneTasks") private var showsDone = false

    private struct DueGroup: Identifiable {
        let title: String
        let todos: [Todo]
        var id: String { title }
    }

    private var chosen: [Todo] { library.todos.filter { todo in tag.map(todo.tags.contains) ?? true } }

    private func groups(of todos: [Todo]) -> [DueGroup] {
        let open = todos.filter { !$0.isDone || ticked.contains($0.id) }.byDay
        let today = Day.start(of: .now)
        return [
            DueGroup(title: "過了日期", todos: open.filter { $0.isLate() }),
            DueGroup(title: "今天", todos: open.filter { $0.day.map { Day.isSame($0, today) } == true }),
            DueGroup(title: "接下來", todos: open.filter { $0.day.map { Day.days(from: today, to: $0) > 0 } == true }),
            DueGroup(title: "沒有日期", todos: open.filter { $0.day == nil }),
        ].filter { !$0.todos.isEmpty }
    }

    /// The latest on top, and those without a date last.
    private func done(of todos: [Todo]) -> [Todo] {
        let done = todos.filter { $0.isDone && !ticked.contains($0.id) }
        return done.filter { $0.day != nil }.byDay.reversed() + done.filter { $0.day == nil }
    }

    var body: some View {
        let chosen = chosen
        let (groups, done) = (groups(of: chosen), done(of: chosen))
        VStack(spacing: 0) {
            head
            if !library.tags.isEmpty { tags }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { group in
                        if group.title != "過了日期" {
                            PanelLabel(group.title).padding(.top, 8)
                        }
                        rows(group.todos)
                    }
                    if groups.isEmpty, library.isLoaded {
                        if let tag {
                            EmptyMessage("「#\(tag)」沒有未完成的待辦", "點一下標籤取消篩選", symbol: "tag")
                        } else if done.isEmpty {
                            EmptyMessage("還沒有待辦", "點 ＋ 記下要做的事，日期可以稍後再加", symbol: "checklist")
                        } else {
                            EmptyMessage("待辦都完成了", "展開下方的清單查看已完成項目", symbol: "checkmark.circle")
                        }
                    }
                    if !done.isEmpty {
                        header(done.count).padding(.top, 12)
                        if showsDone { rows(done) }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
                .animation(.glide, value: groups.flatMap(\.todos).map(\.id))
                .column(.leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .endsAboveTabs()
        }
        .background { theme.editorBg.color.ignoresSafeArea() }
        .sensoryFeedback(.impact(weight: .light), trigger: ticked)
        .onAppear { ticked = [] }
        .onChange(of: library.tags) { if let tag, !library.tags.contains(tag) { self.tag = nil } }
    }

    private var head: some View {
        let openCount = library.todos.filter { !$0.isDone }.count
        let lateCount = library.todos.filter { !$0.isDone && $0.isLate() }.count
        return ScreenHead {
            HeadNumber(
                number: openCount, name: Library.Tab.tasks.title, detail: lateCount > 0 ? "\(lateCount) 件過期" : "",
                isLate: true)
        } buttons: {
            if library.notes.contains(where: { $0.id == Todo.inbox }) {
                Menu {
                    Button("打開「\(Vault.stem(of: Todo.inbox))」筆記", systemImage: "doc.text") { library.open(Todo.inbox) }
                } label: {
                    HeadLabel(symbol: "ellipsis")
                }
                .accessibilityLabel("更多")
            }
        }
    }

    private var tags: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                plainTag("全部", isOn: tag == nil) { tag = nil }
                ForEach(library.tags, id: \.self) { name in
                    plainTag("#" + name, isOn: tag == name) { tag = tag == name ? nil : name }
                }
            }
            .padding(.horizontal, PageMetrics.padding)
            .padding(.vertical, 8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tags")
    }

    private func plainTag(_ title: String, isOn: Bool, choose: @escaping () -> Void) -> some View {
        Button { withAnimation(.quick) { choose() } } label: {
            Text(title)
                .font(.system(size: 14, weight: isOn ? .medium : .regular))
                .foregroundStyle(isOn ? theme.accent.text.color : theme.textMuted.color)
                .frame(minHeight: 32)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.94))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func rows(_ todos: [Todo]) -> some View {
        ForEach(todos) { todo in
            TodoRow(todo: todo) {
                if todo.isDone { ticked.remove(todo.id) } else { ticked.insert(todo.id) }
                library.toggle(todo)
            }
        }
    }

    private func header(_ count: Int) -> some View {
        Button { withAnimation(.glide) { showsDone.toggle() } } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    .rotationEffect(.degrees(showsDone ? 90 : 0))
                    .frame(width: 20, height: 44)
                Text("已完成 \(count)").interfaceFont(13, style: .footnote)
                Spacer(minLength: 0)
            }
            .padding(.leading, TodoRow.boxEdge)
            .foregroundStyle(theme.textMuted.color)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(showsDone ? "已展開" : "已收合")
    }
}
