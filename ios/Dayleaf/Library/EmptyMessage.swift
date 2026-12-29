import SwiftUI

/// What there is to say when there is nothing to show.
struct EmptyMessage: View {
    let text: String
    let detail: String?
    let symbol: String?
    @Environment(\.theme) private var theme

    init(_ text: String, _ detail: String? = nil, symbol: String? = nil) {
        self.text = text
        self.detail = detail
        self.symbol = symbol
    }

    var body: some View {
        VStack(spacing: 7) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(theme.textDim.color)
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
            }
            Text(text).interfaceFont(16, bold: true).foregroundStyle(theme.text.color)
            if let detail {
                Text(detail).interfaceFont(14, style: .subheadline).foregroundStyle(theme.textMuted.color)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
