import SwiftUI

/// Jottings precede the diary and scroll with it.
struct DayPanel: View {
    let day: Date
    let thoughts: [Thought]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(thoughts) { ThoughtRow(thought: $0, day: day).transition(.opacity) }
            Divider().padding(.top, 8)
        }
        .animation(.glide, value: thoughts.map(\.id))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dayPanel")
    }
}

/// What the rows below have in common.
struct PanelLabel: View {
    let title: String
    @Environment(\.theme) private var theme

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title).interfaceFont(13, style: .footnote).foregroundStyle(theme.textMuted.color)
            .padding(.leading, TodoRow.boxEdge)
            .frame(minHeight: 32)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Something that was jotted down, with its time. It is sorted out from here.
private struct ThoughtRow: View {
    let thought: Thought
    let day: Date
    @Environment(Library.self) private var library
    @Environment(Capture.self) private var capture
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 46

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Button { capture.open(thought) } label: {
                Group {
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 2) { time; text }
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            time.frame(width: timeWidth, alignment: .leading)
                            text
                        }
                    }
                }
                .padding(.vertical, 6)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(thought.plainText)
            .accessibilityValue(thought.time ?? "")
            Menu { menu } label: {
                Image(systemName: "ellipsis").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.textMuted.color)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("隨手記選項")
        }
        .contentShape([.contextMenuPreview, .hoverEffect], Leaf.row)
        .contextMenu { menu }
    }

    private var time: some View {
        Text(thought.time ?? "").font(.interface(13, style: .footnote).monospacedDigit())
            .foregroundStyle(theme.textMuted.color)
    }

    private var text: some View {
        BlockList(blocks: DayleafCore.parse(thought.text).blocks)
            .environment(\.selectsText, false)
            .environment(\.showsLinkCards, false)
            .environment(\.noteFolder, Vault.url(Day.Part.thoughts.folder))
    }

    @ViewBuilder private var menu: some View {
        Button("放進日記", systemImage: Day.Part.diary.symbol) { library.moveToDiary(thought, of: day) }
        Button("變成待辦", systemImage: "checklist") { library.makeTask(of: thought) }
        Button("拷貝", systemImage: "doc.on.doc") { UIPasteboard.general.string = thought.text }
        Section {
            Button("刪除", systemImage: "trash", role: .destructive) { library.delete(thought) }
        }
    }
}
