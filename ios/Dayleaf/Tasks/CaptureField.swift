import SwiftUI

/// Return must finish a task before the next key reaches the text view, even between SwiftUI updates.
struct CaptureField: UIViewRepresentable {
    @Binding var text: String
    @Binding var isWriting: Bool
    let mode: Capture.Mode
    let title: String
    let send: () -> Void
    let tab: () -> Void
    @Environment(\.theme) private var theme

    final class Field: UITextView {
        var tab: (() -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            requestFocus()
        }

        func requestFocus() {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window?.isKeyWindow == true, !self.isFirstResponder else { return }
                self.becomeFirstResponder()
            }
        }

        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            if presses.contains(where: { $0.key?.keyCode == .keyboardTab && $0.key?.modifierFlags.isEmpty == true }) {
                tab?()
                return
            }
            super.pressesBegan(presses, with: event)
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: CaptureField

        init(_ parent: CaptureField) { self.parent = parent }

        func textViewDidChange(_ view: UITextView) {
            parent.text = view.text
            view.invalidateIntrinsicContentSize()
        }

        func textViewDidBeginEditing(_ view: UITextView) {
            if !parent.isWriting { parent.isWriting = true }
        }

        func textViewDidEndEditing(_ view: UITextView) {
            if parent.isWriting { parent.isWriting = false }
        }

        func textView(_ view: UITextView, shouldChangeTextIn range: NSRange, replacementText string: String) -> Bool {
            guard string == "\n", parent.mode != .note, view.markedTextRange == nil else { return true }
            parent.text = view.text
            parent.send()
            view.text = parent.text
            view.invalidateIntrinsicContentSize()
            return false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> Field {
        let view = Field()
        view.backgroundColor = .clear
        view.font = .systemFont(ofSize: 18)
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.accessibilityIdentifier = "entry"
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: Field, context: Context) {
        context.coordinator.parent = self
        view.tab = tab
        view.accessibilityLabel = title
        view.textColor = theme.text.ui
        view.tintColor = theme.accent.fill
        if view.markedTextRange == nil, view.text != text { view.text = text }
        if !isWriting, view.isFirstResponder { view.resignFirstResponder() }
        if isWriting, !view.isFirstResponder, view.window != nil {
            view.requestFocus()
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
        guard let width = proposal.width, let font = uiView.font else { return nil }
        let line = ceil(font.lineHeight)
        let height = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let limits: ClosedRange<CGFloat> = mode == .folder ? line...line : (line * 3)...(line * 9)
        return CGSize(width: width, height: min(limits.upperBound, max(limits.lowerBound, height)))
    }
}
