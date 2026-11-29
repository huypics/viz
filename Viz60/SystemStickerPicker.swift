import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The system emoji keyboard contains Apple's unified emoji/sticker grid and
/// native search. It opens directly, with no intermediate typing instructions.
struct SystemStickerPickerSheet: View {
    let onSticker: (UIImage) -> Void
    let onEmoji: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").frame(width: 44, height: 44)
                }.accessibilityLabel("Close stickers")
                Spacer()
                Text("Stickers").font(.headline)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }.padding(.horizontal, 12)
            StickerInput(onSticker: onSticker, onEmoji: onEmoji)
                .frame(height: 1).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(uiColor: .systemBackground))
    }
}

private final class StickerTextView: UITextView {
    override var textInputMode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage == "emoji" } ?? super.textInputMode
    }
    override var textInputContextIdentifier: String? { "studio.viz.stickers" }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { DispatchQueue.main.async { [weak self] in self?.becomeFirstResponder() } }
    }
}

private struct StickerInput: UIViewRepresentable {
    let onSticker: (UIImage) -> Void
    let onEmoji: (String) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> StickerTextView {
        let view = StickerTextView()
        view.backgroundColor = .clear
        view.font = .systemFont(ofSize: 64)
        view.allowsEditingTextAttributes = true
        view.supportsAdaptiveImageGlyph = true
        view.pasteConfiguration = UIPasteConfiguration(forAccepting: UIImage.self)
        view.delegate = context.coordinator
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.accessibilityIdentifier = "stickers.systemInput"
        return view
    }
    func updateUIView(_ view: StickerTextView, context: Context) { }
    static func dismantleUIView(_ view: StickerTextView, coordinator: Coordinator) { view.resignFirstResponder() }

    final class Coordinator: NSObject, UITextViewDelegate {
        let parent: StickerInput
        private var submitted = false
        init(_ parent: StickerInput) { self.parent = parent }
        func textViewDidChange(_ textView: UITextView) {
            guard !submitted else { return }
            let text = textView.attributedText ?? NSAttributedString(string: "")
            var image: UIImage?
            text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { attributes, range, stop in
                if let attachment = attributes[.attachment] as? NSTextAttachment {
                    image = attachment.image ?? attachment.fileWrapper?.regularFileContents.flatMap(UIImage.init(data:))
                }
                if let glyph = attributes[.adaptiveImageGlyph] as? NSAdaptiveImageGlyph {
                    image = UIImage(data: glyph.imageContent)
                    if image == nil {
                        let value = NSMutableAttributedString(attributedString: text.attributedSubstring(from: range))
                        value.addAttribute(.font, value: UIFont.systemFont(ofSize: 224), range: NSRange(location: 0, length: value.length))
                        image = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 280)).image { _ in
                            value.draw(in: CGRect(x: 0, y: 0, width: 256, height: 280))
                        }
                    }
                }
                if image != nil { stop.pointee = true }
            }
            if let image { submitted = true; parent.onSticker(image); return }
            let value = text.string.replacingOccurrences(of: "\u{fffc}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { submitted = true; parent.onEmoji(value) }
        }
    }
}
