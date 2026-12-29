import SwiftUI

/// The panel above the keyboard for a new note, a task that is changed, and what is jotted down from anywhere.
struct CapturePanel: View {
    @Environment(Capture.self) private var capture
    @Environment(Bars.self) private var bars
    @Environment(\.theme) private var theme
    @Environment(Desk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var panelTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .scale(scale: 0.4, anchor: .bottomTrailing).combined(with: .opacity)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if capture.isOpen {
                Button { capture.close() } label: {
                    Color.black.opacity(theme.dark ? 0.4 : 0.12).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("關閉")
                .ignoresSafeArea()
                .transition(.opacity)
                Panel()
                    .padding(.leading, desk.sidebarWidth)
                    .measured(as: .capture, in: bars)
                    .transition(panelTransition)
            }
        }
        .animation(reduceMotion ? nil : .quick, value: capture.isOpen)
    }
}

private struct Panel: View {
    @Environment(Capture.self) private var capture
    @Environment(Library.self) private var library
    @Environment(\.theme) private var theme
    @State private var isWriting = true
    /// What there is to choose from right now.
    @State private var choosing: Choice?
    @State private var isPickingDay = false
    @State private var pickedDay = Date.now
    @State private var isNamingTag = false
    @State private var newTag = ""
    /// Counts what was sent without closing the panel.
    @State private var sent = 0

    @State private var templates: [NoteTemplate] = []

    private enum Choice { case tags }

    var body: some View {
        @Bindable var capture = capture
        VStack(alignment: .leading, spacing: 12) {
            CaptureField(text: $capture.input, isWriting: $isWriting, mode: capture.mode,
                         title: capture.title(of: capture.mode), send: sendLine, tab: nextMode)
                .overlay(alignment: .topLeading) {
                    if capture.input.isEmpty, !capture.isChanging {
                        Text(placeholder).font(.system(size: 18)).foregroundStyle(theme.textDim.color)
                            .allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, 10)
            if capture.mode == .task, let understood = understoodLine, !understood.isEmpty {
                Text(understood)
                    .interfaceFont(13, style: .footnote)
                    .foregroundStyle(theme.accent.text.color)
                    .padding(.horizontal, 10)
                    .transition(.opacity)
                    .accessibilityIdentifier("entryDay")
            }
            if capture.mode == .task, choosing != nil || capture.taskDay != nil || !capture.tags.isEmpty { options }
            HStack(spacing: 4) {
                if let todo = capture.todo {
                    delete { library.delete(todo) }
                } else if let thought = capture.thought {
                    delete { library.delete(thought) }
                } else {
                    ViewThatFits(in: .horizontal) {
                        modes.fixedSize()
                        ScrollView(.horizontal, showsIndicators: false) { modes }.frame(height: 38)
                    }
                }
                Spacer(minLength: 0)
                if capture.mode == .task {
                    tool("日期", "calendar") { pickDay() }
                    toggle("標籤", "tag", .tags, isOn: !capture.tags.isEmpty)
                }
                if capture.mode == .note { tool("展開", "arrow.up.left.and.arrow.down.right") { capture.expand() } }
                Button { capture.send() } label: {
                    Image(systemName: capture.isChanging ? "checkmark" : "arrow.up")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(theme.editorBg.color)
                        .frame(width: 40, height: 40)
                        .background(theme.ink, in: .circle)
                        .contentShape(.circle.inset(by: -3))
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .disabled(capture.isEmpty)
                .opacity(capture.isEmpty ? 0.3 : 1)
                .accessibilityLabel(capture.isChanging ? "完成" : "加入")
            }
            if capture.mode == .note { templateRow }
        }
        .padding(14)
        .padding(.top, 4)
        .glassPanel(theme, radius: 28)
        .frame(maxWidth: 560)
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .animation(.snappy(duration: 0.24, extraBounce: 0), value: capture.mode)
        .animation(.quick, value: capture.isEmpty)
        .animation(.quick, value: choosing)
        .sensoryFeedback(.selection, trigger: capture.mode)
        .sensoryFeedback(.success, trigger: sent)
        .accessibilityAddTraits(.isModal)
        .onAppear { (isWriting, templates) = (true, Capture.templates) }
        .sheet(isPresented: $isPickingDay, onDismiss: { isWriting = true }) {
            dateSheet
        }
        .alert("新增標籤", isPresented: $isNamingTag) {
            TextField("名稱", text: $newTag)
            Button("新增") {
                if let tag = Todo.tag(from: newTag), !capture.tags.contains(tag) { capture.tags.append(tag) }
                (newTag, isWriting) = ("", true)
            }
            Button("取消", role: .cancel) { (newTag, isWriting) = ("", true) }
        }
    }

    private var placeholder: String {
        switch capture.mode {
        case .day: "記下剛才的想法"
        case .task: "新增待辦，例如 1/21 看牙醫"
        case .note: "輸入標題或直接開始寫"
        case .folder: "資料夾名稱"
        }
    }

    private var understoodLine: String? {
        let parsed = Words(capture.text)
        var parts: [String] = []
        parts.append(contentsOf: parsed.tags.map { "#\($0)" })
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private func sendLine() {
        guard !capture.isEmpty else { return }
        capture.send(goesOn: !capture.isChanging)
        if capture.text.isEmpty { sent += 1 }
    }

    private func nextMode() {
        guard !capture.isChanging else { return }
        switch capture.mode {
        case .day: capture.mode = .task
        case .task: capture.mode = .note
        case .note: capture.mode = .folder
        case .folder: capture.mode = .day
        }
    }

    /// What a new note can start from. It ends at the edges of the panel.
    private var templateRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Typst", isOn: false) { capture.startTypst() }
                ForEach(templates) { template in
                    chip(template.name, isOn: false) { capture.start(from: template) }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -12)
        .fadesAtEdges()
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("範本")
        .accessibilityIdentifier("templates")
    }

    private var modes: some View {
        HStack(spacing: 0) {
            ForEach(Capture.Mode.allCases, id: \.self) { mode in
                if mode == .folder {
                    Button { capture.mode = .folder } label: {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 16))
                            .foregroundStyle(capture.mode == .folder ? theme.accent.text.color : theme.text.color)
                            .frame(width: 38, height: 36)
                            .background(capture.mode == .folder ? theme.accent.soft.color : .clear, in: Leaf.chip)
                            .contentShape(.rect)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("新增資料夾")
                    .accessibilityAddTraits(capture.mode == .folder ? .isSelected : [])
                } else {
                    SegmentButton(title: capture.title(of: mode), isOn: capture.mode == mode, inset: 5) {
                        capture.mode = mode
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// What was chosen, or what there is to choose from. A menu would put the keyboard away.
    private var options: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                switch choosing {
                case .tags: tags
                case nil:
                    if let day = capture.taskDay { chip(Day.label(of: day), "calendar", isOn: true) { pickDay() } }
                    ForEach(capture.tags, id: \.self) { tag in chip(tag, isOn: true) { choosing = .tags } }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -12)
        .fadesAtEdges()
        .id(choosing)
        .transition(.opacity)
        .animation(.quick, value: capture.day)
        .animation(.quick, value: capture.tags)
    }

    /// Opens the choices for the date or the tags.
    private func toggle(_ title: String, _ symbol: String, _ choice: Choice, isOn: Bool) -> some View {
        Button {
            if choice == .tags, library.tags.isEmpty, capture.tags.isEmpty {
                isNamingTag = true
            } else {
                choosing = choosing == choice ? nil : choice
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isOn || choosing == choice ? theme.accent.text.color : theme.text.color)
                .frame(width: 38, height: 38)
                .background(choosing == choice ? theme.accent.soft.color : .clear, in: Leaf.chip)
                .contentShape(.rect.inset(by: -3))
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(title)
        .accessibilityAddTraits(choosing == choice ? .isSelected : [])
    }

    private func pickDay() {
        choosing = nil
        pickedDay = capture.taskDay ?? .now
        isWriting = false
        isPickingDay = true
    }

    private func applyDay(_ day: Date?) {
        capture.selectDay(day.map { Day.start(of: $0) })
        isPickingDay = false
    }

    private var dateSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        ForEach(DayChoices.all, id: \.title) { title, _, date in
                            chip(title, isOn: Day.isSame(pickedDay, date)) { applyDay(date) }
                        }
                    }
                    DatePicker("日期", selection: $pickedDay, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .environment(\.locale, Day.locale)
                        .tint(theme.accent.fill.color)
                    Button("不設日期") { applyDay(nil) }.frame(minHeight: 44)
                }
                .padding(.horizontal, 16)
            }
            .navigationTitle("待辦日期")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { isPickingDay = false } }
                ToolbarItem(placement: .confirmationAction) { Button("完成") { applyDay(pickedDay) } }
            }
        }
        .presentationDetents([.height(530), .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var tags: some View {
        // Also those that were just made up.
        ForEach(library.tags + capture.tags.filter { !library.tags.contains($0) }, id: \.self) { tag in
            let isOn = capture.tags.contains(tag)
            chip(tag, isOn: isOn) {
                if isOn { capture.tags.removeAll { $0 == tag } } else { capture.tags.append(tag) }
            }
        }
        chip("新增", "plus", isOn: false) { isNamingTag = true }
            .accessibilityLabel("新增標籤")
    }

    private func chip(
        _ title: String, _ symbol: String? = nil, isOn: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { Chip(title: title, symbol: symbol, isOn: isOn) }
            .buttonStyle(PressStyle(scale: 0.94))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func delete(_ action: @escaping () -> Void) -> some View {
        tool("刪除", "trash") {
            capture.close()
            action()
        }
    }

    private func tool(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(theme.text.color)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(title)
    }
}
