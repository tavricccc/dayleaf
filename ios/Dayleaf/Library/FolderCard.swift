import SwiftUI

/// A folder with its newest notes peeking out of it. It opens under the finger, and wider when
/// something is dragged over it.
struct FolderCard: View {
    let name: String
    let notes: [Note]
    let count: Int
    var icon = FolderIcon.folder
    var isOpen = false
    /// Set while items are being chosen.
    var isChosen: Bool?
    /// Something is about to be dropped into it.
    var isTarget = false
    var path = ""
    var zoom: Namespace.ID?
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .aspectRatio(1.22, contentMode: .fit)
                    .overlay { GeometryReader { folder(in: $0.size) } }
                    .zoomSource(path, in: zoom)
                    .background {
                        FolderSide(isFront: false)
                            .fill(theme.folder)
                            .paperShadow(theme)
                    }
                    .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 14, style: .continuous))
                if let isChosen {
                    SelectionDot(isOn: isChosen)
                        .padding(8)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .interfaceFont(15, bold: true, style: .subheadline)
                    .foregroundStyle(theme.text.color)
                    .lineLimit(1)
                Text(count.formatted())
                    .interfaceFont(13, style: .footnote)
                    .foregroundStyle(theme.textMuted.color)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
    }

    private func folder(in size: CGSize) -> some View {
        let flap: CGFloat = isOpen || isTarget ? 1 : 0
        let mouth: CGFloat = isTarget ? 1 : 0
        return ZStack(alignment: .topLeading) {
            FolderSide(isFront: false)
                .fill(theme.folder)
                .brightness(theme.dark ? -0.025 : -0.015)
            ForEach(Array(notes.prefix(3).enumerated()).reversed(), id: \.element.id) { index, note in
                paper(note, at: index, in: size, flap: flap, mouth: mouth)
            }
            FolderSide(isFront: true, flap: flap, mouth: mouth)
                .fill(theme.folder)
                .overlay {
                    FolderSide(isFront: true, flap: flap, mouth: mouth)
                        .stroke(theme.dark ? .white.opacity(0.08) : theme.line, lineWidth: theme.dark ? 1 : 0.75)
                }
                .overlay(alignment: .bottomLeading) {
                    if icon != .folder {
                        Image(systemName: icon.symbol)
                            .font(.system(size: size.width * 0.09, weight: .regular))
                            .foregroundStyle(theme.textMuted.color)
                            .padding(size.width * 0.07)
                    }
                }
                .shadow(color: .black.opacity(theme.dark ? 0.32 : 0.08), radius: 5, y: -2)
                .animation(.interpolatingSpring(stiffness: 260, damping: 21), value: isOpen)
                .animation(.interpolatingSpring(stiffness: 300, damping: 23), value: isTarget)
        }
    }

    /// Where the papers rest, and how far they come out: offset by width and height, and degrees.
    private static let rest: [(CGFloat, CGFloat, Double)] = [(0, 0.135, 0), (0.025, 0.075, 1.5), (-0.025, 0.025, -1.5)]
    private static let pulled: [(CGFloat, CGFloat, Double)] = [(0, -0.07, 0), (0.03, -0.065, 2), (-0.03, -0.06, -2.5)]
    private static let springs: [(Double, Double)] = [(320, 21), (230, 18), (170, 15.5)]

    private func paper(_ note: Note, at index: Int, in size: CGSize, flap: CGFloat, mouth: CGFloat) -> some View {
        let rest = Self.rest[index]
        let pulled = Self.pulled[index]
        let out = flap + mouth * 0.4
        return VStack(alignment: .leading, spacing: 3) {
            Text(note.name)
                .interfaceFont(13, bold: true, style: .caption2)
                .foregroundStyle(theme.text.color)
                .lineLimit(1)
            Text(note.excerpt)
                .interfaceFont(11, style: .caption2)
                .foregroundStyle(theme.textMuted.color)
                .lineLimit(3)
        }
        .padding(8)
        .frame(width: size.width * 0.89, height: size.height * 0.72, alignment: .topLeading)
        .background(theme.paper, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(theme.dark ? .white.opacity(0.08) : theme.line, lineWidth: 0.75)
        }
        .shadow(color: .black.opacity(theme.dark ? 0.3 : 0.08), radius: 3, y: 1)
        .rotationEffect(.degrees(rest.2 + pulled.2 * out))
        .offset(
            x: size.width * (0.055 + rest.0 + pulled.0 * out),
            y: size.height * (rest.1 + pulled.1 * out))
        .animation(
            .interpolatingSpring(stiffness: Self.springs[index].0, damping: Self.springs[index].1),
            value: out)
    }
}

/// Back or front of a folder: a tab on the left that slopes down to the right.
private struct FolderSide: Shape {
    var isFront: Bool
    /// 0 closed, 1 tilted towards the viewer.
    var flap: CGFloat = 0
    var mouth: CGFloat = 0

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(flap, mouth) }
        set { (flap, mouth) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let (w, h) = (rect.width, rect.height)
        let radius = min(14, w * 0.1, h * 0.1)
        let unit = min(w / 190, 1)
        let lean = h * (0.03 * flap + 0.045 * mouth)
        let left = isFront ? h * 0.54 + lean : 0
        let right = isFront ? h * 0.64 + lean : h * 0.12
        let inset = isFront ? -3 * flap - 7 * mouth : 0
        let step = w * (isFront ? 0.44 : 0.4)
        let slope: [CGFloat] = isFront ? [-16, 6, 6, 26] : [-22, -6, -2, 14]
        let x = slope.map { step + $0 * unit }

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x, y: rect.minY + y) }
        var path = Path()
        path.move(to: point(inset, left + radius))
        path.addQuadCurve(to: point(inset + radius, left), control: point(inset, left))
        path.addLine(to: point(x[0], left))
        path.addCurve(to: point(x[3], right), control1: point(x[1], left), control2: point(x[2], right))
        path.addLine(to: point(w - inset - radius, right))
        path.addQuadCurve(to: point(w - inset, right + radius), control: point(w - inset, right))
        path.addLine(to: point(w, h - radius))
        path.addQuadCurve(to: point(w - radius, h), control: point(w, h))
        path.addLine(to: point(radius, h))
        path.addQuadCurve(to: point(0, h - radius), control: point(0, h))
        path.closeSubpath()
        return path
    }
}

/// Opens the folder while it is pressed.
struct FolderButtonStyle: ButtonStyle {
    let card: (_ isPressed: Bool) -> FolderCard

    func makeBody(configuration: Configuration) -> some View { card(configuration.isPressed) }
}
