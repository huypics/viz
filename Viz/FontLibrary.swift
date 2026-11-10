import CoreText
import Foundation

nonisolated struct FontChoice: Identifiable, Sendable {
    let id: Int
    let name: String
    let postScript: String
    let weight: Int
}

nonisolated enum FontLibrary {
    private static let families: [(String, String)] = [
        ("Noto Sans", "NotoSans-Regular"),
        ("Noto Serif", "NotoSerif-Regular"),
        ("Noto Sans JP", "NotoSansJP-Thin"),
        ("Noto Sans KR", "NotoSansKR-Thin"),
        ("Noto Sans SC", "NotoSansSC-Thin")
    ]
    private static let weights = [("Light", 300), ("Regular", 400), ("Medium", 500), ("Bold", 700)]
    private static let legacyChoices: [FontChoice] = families.enumerated().flatMap { index, family in
        weights.enumerated().map { style, weight in
            FontChoice(id: index * weights.count + style, name: "\(family.0) \(weight.0)",
                       postScript: family.1, weight: weight.1)
        }
    }
    // IDs 0...19 are retained for projects saved before Viz 2.1.
    static let choices: [FontChoice] = [
        FontChoice(id: 20, name: "Noto Sans · Modern", postScript: "NotoSans-Regular", weight: 400),
        FontChoice(id: 21, name: "Noto Serif · Classic", postScript: "NotoSerif-Regular", weight: 400),
        FontChoice(id: 22, name: "DM Sans · Minimal", postScript: "DMSans-9ptRegular", weight: 400),
        FontChoice(id: 23, name: "Outfit · Geometric", postScript: "Outfit-Thin", weight: 500),
        FontChoice(id: 24, name: "Space Grotesk · Tech", postScript: "SpaceGrotesk-Light", weight: 500),
        FontChoice(id: 25, name: "Playfair Display · Elegant", postScript: "PlayfairDisplay-Regular", weight: 400),
        FontChoice(id: 26, name: "Bebas Neue · Poster", postScript: "BebasNeue-Regular", weight: 400),
        FontChoice(id: 27, name: "Barlow Condensed · Compact", postScript: "BarlowCondensed-Regular", weight: 400),
        FontChoice(id: 28, name: "Caveat · Handwritten", postScript: "Caveat-Regular", weight: 400),
        FontChoice(id: 29, name: "Pacifico · Script", postScript: "Pacifico-Regular", weight: 400),
        FontChoice(id: 30, name: "Manrope · Clean", postScript: "Manrope-ExtraLight", weight: 500),
        FontChoice(id: 31, name: "Fraunces · Editorial", postScript: "Fraunces-9ptBlack", weight: 700),
        FontChoice(id: 32, name: "Oswald · Cinematic", postScript: "Oswald-Regular", weight: 400),
        FontChoice(id: 33, name: "Righteous · Playful", postScript: "Righteous-Regular", weight: 400),
        FontChoice(id: 34, name: "Abril Fatface · Display", postScript: "AbrilFatface-Regular", weight: 400),
        FontChoice(id: 35, name: "Rubik · Rounded", postScript: "Rubik-Light", weight: 500),
        FontChoice(id: 36, name: "Syne · Graphic", postScript: "Syne-Regular", weight: 500),
        FontChoice(id: 37, name: "Noto Sans JP · Japanese", postScript: "NotoSansJP-Thin", weight: 500),
        FontChoice(id: 38, name: "Noto Sans KR · Korean", postScript: "NotoSansKR-Thin", weight: 500),
        FontChoice(id: 39, name: "Noto Sans SC · Chinese", postScript: "NotoSansSC-Thin", weight: 500)
    ]
    static func choice(for id: Int) -> FontChoice {
        if let item = choices.first(where: { $0.id == id }) { return item }
        if (0..<legacyChoices.count).contains(id) { return legacyChoices[id] }
        return choices[0]
    }

    static func font(for choice: Int, size: CGFloat) -> CTFont {
        let item = Self.choice(for: choice)
        let descriptor = CTFontDescriptorCreateWithNameAndSize(item.postScript as CFString, size)
        let weightAxis = NSNumber(value: UInt32(0x77676874)) // 'wght'
        let weighted = CTFontDescriptorCreateCopyWithVariation(descriptor, weightAxis, CGFloat(item.weight))
        return CTFontCreateWithFontDescriptor(weighted, size, nil)
    }

    static func fallback(for character: String, selected: Int, size: CGFloat) -> CTFont? {
        let scalars = character.unicodeScalars
        let isKorean = scalars.contains { (0x1100...0x11FF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value) }
        let isJapanese = scalars.contains { (0x3040...0x30FF).contains($0.value) }
        let isHan = scalars.contains { (0x3400...0x9FFF).contains($0.value) }
        if isKorean { return font(for: 38, size: size) }
        if isJapanese { return font(for: 37, size: size) }
        if isHan {
            if [37, 38, 39].contains(selected) {
                let selectedFont = font(for: selected, size: size)
                if hasGlyphs(selectedFont, for: character) { return selectedFont }
            }
            return font(for: 39, size: size)
        }
        let base = font(for: selected, size: size)
        return hasGlyphs(base, for: character) ? nil : font(for: 20, size: size)
    }
    static func hasGlyphs(_ base: CTFont, for character: String) -> Bool {
        let units = Array(character.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        return units.withUnsafeBufferPointer { chars in
            glyphs.withUnsafeMutableBufferPointer { output in
                CTFontGetGlyphsForCharacters(base, chars.baseAddress!, output.baseAddress!, units.count)
            }
        }
    }
}
