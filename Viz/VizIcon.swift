import SwiftUI

/// Tabler Outline is Viz's editing icon language. Every asset uses the original
/// 24×24 grid and 2-point stroke. Buttons own their ≥44-point hit area.
struct VizIcon: View {
    enum Symbol: String {
        case trim, filter, adjust, text, sticker, sound, overlay, speed, rotate
        case layers, volume, export, back, undo, redo, delete, x, check
    }

    let symbol: Symbol
    var size: CGFloat = 24

    init(_ symbol: Symbol, size: CGFloat = 24) {
        self.symbol = symbol
        self.size = size
    }

    var body: some View {
        Image("tabler-\(symbol.rawValue)")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
