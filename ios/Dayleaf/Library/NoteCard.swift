import SwiftUI

/// A note as a small sheet of paper that shows how it begins, with its name and date below.
struct NoteCard: View {
    let note: Note
    var isPinned = false
    /// Set while things are being chosen.
    var isChosen: Bool?
    var zoom: Namespace.ID?
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .aspectRatio(1.12, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        Text(note.excerpt)
                            .interfaceFont(12, style: .caption)
                            .lineSpacing(3)
                            .foregroundStyle(theme.textMuted.color)
                            .padding(14)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .clipped()
                            .mask {
                                LinearGradient(
                                    stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)],
                                    startPoint: .top, endPoint: .bottom)
                            }
                    }
                    .flatPaper(theme, radius: 14)
                    .zoomSource(note.id, in: zoom)
                    .paperShadow(theme)
                if let isChosen {
                    SelectionDot(isOn: isChosen)
                        .padding(8)
                        .transition(.scale.combined(with: .opacity))
                } else if isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(theme.textMuted.color)
                        .frame(width: 22, height: 22)
                        .background(theme.paper, in: .circle)
                        .padding(8)
                        .accessibilityLabel("已釘選")
                        .transition(.scale.combined(with: .opacity))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(note.name)
                    .interfaceFont(15, bold: true, style: .subheadline)
                    .foregroundStyle(theme.text.color)
                    .lineLimit(1)
                Text(note.modified.listLabel)
                    .interfaceFont(13, style: .footnote)
                    .foregroundStyle(theme.textMuted.color)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
    }
}

/// A folder above the cards.
struct FolderChip: View {
    let name: String
    let symbol: String
    let count: Int
    /// Set while things are being chosen.
    var isChosen: Bool?
    /// Something is about to be dropped on it.
    var isTarget = false
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 8) {
            if let isChosen {
                SelectionDot(isOn: isChosen).transition(.scale.combined(with: .opacity))
            } else {
                Image(systemName: symbol).font(.system(size: 15, weight: .regular))
            }
            Text(name).lineLimit(1)
            if count > 0 { Text(count.formatted()).interfaceFont(13, style: .footnote).opacity(0.6) }
        }
        .interfaceFont(15, style: .subheadline)
        .foregroundStyle(isTarget ? theme.accent.onFill.color : theme.text.color)
        .padding(.horizontal, 14)
        .frame(minHeight: 42)
        .frame(maxWidth: 260)
        .fixedSize(horizontal: true, vertical: false)
        .background(
            isTarget ? theme.accent.fill.color : theme.folder,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            if theme.dark && !isTarget {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.08), lineWidth: 1)
            }
        }
        .paperShadow(theme)
        .contentShape(.rect.inset(by: -2))
        .animation(.quick, value: isTarget)
    }
}
