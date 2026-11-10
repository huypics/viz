import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreText
import Foundation

/// Core Text rasterization and Core Image composition are sampled at video timeline time.
/// Each AVVideoComposition owns one renderer, so preview and export use this same implementation.
nonisolated final class TextRenderer: @unchecked Sendable {
    private let lock = NSLock()
    private let layers: [TextLayer]
    private var cache: [String: CGImage] = [:]
    private var cacheOrder: [String] = []

    init(layers: [TextLayer]) { self.layers = layers }

    func draw(over base: CIImage, at time: Double) -> CIImage {
        lock.lock()
        defer { lock.unlock() }
        var result = base
        for layer in layers where time >= layer.start && time < layer.end && !layer.text.isEmpty {
            let progress = min(1, max(0, min(time - layer.start, layer.end - time) / max(0.05, layer.animationDuration)))
            let shownText: String
            if layer.animation == .typewriter {
                shownText = String(layer.text.prefix(max(1, Int(ceil(Double(layer.text.count) * min(1, (time - layer.start) / max(0.05, layer.animationDuration)))))))
            } else { shownText = layer.text }
            let key = "\(layer.id.uuidString):\(Int(base.extent.width)):\(shownText)"
            let image: CGImage
            if let cached = cache[key] { image = cached }
            else {
                guard let rendered = render(layer: layer, text: shownText, videoWidth: base.extent.width) else { continue }
                image = rendered
                cache[key] = rendered; cacheOrder.append(key)
                if cacheOrder.count > 48 { cache.removeValue(forKey: cacheOrder.removeFirst()) }
            }
            var content = CIImage(cgImage: image)
            let angle = layer.rotation * .pi / 180
            var animatedScale = 1.0
            var slide = 0.0
            switch layer.animation {
            case .slide: slide = (1 - progress) * base.extent.width * 0.25
            case .zoom: animatedScale = 0.5 + 0.5 * progress
            case .pop: animatedScale = 0.65 + 0.35 * progress + 0.12 * sin(progress * .pi)
            case .bounce: animatedScale = 1 + (1 - progress) * 0.18 * sin(progress * .pi * 3)
            default: break
            }
            let scale = animatedScale
            let a = scale * cos(angle), b = scale * sin(angle)
            let c = -scale * sin(angle), d = scale * cos(angle)
            let targetX = base.extent.minX + base.extent.width * layer.centerX + slide
            let targetY = base.extent.minY + base.extent.height * (1 - layer.centerY)
            content = content.transformed(by: CGAffineTransform(a: a, b: b, c: c, d: d,
                tx: targetX - a * content.extent.midX - c * content.extent.midY,
                ty: targetY - b * content.extent.midX - d * content.extent.midY))
            let alphaValue = layer.opacity * (layer.animation == .fade ? progress : 1)
            if alphaValue < 1 {
                let alpha = CIFilter.colorMatrix(); alpha.inputImage = content
                alpha.aVector = CIVector(x: 0, y: 0, z: 0, w: alphaValue)
                content = alpha.outputImage ?? content
            }
            let composite = CIFilter.sourceOverCompositing()
            composite.inputImage = content; composite.backgroundImage = result
            result = composite.outputImage ?? result
        }
        return result.cropped(to: base.extent)
    }

    private func render(layer: TextLayer, text: String, videoWidth: CGFloat) -> CGImage? {
        let fontSize = max(8, CGFloat(layer.fontSize * layer.scale) * videoWidth / 1080)
        let font = FontLibrary.font(for: layer.fontChoice, size: fontSize)
        let foreground = color(layer.color, alpha: 1)
        let attributed = NSMutableAttributedString(string: text)
        let full = NSRange(location: 0, length: attributed.length)
        attributed.addAttributes([kCTFontAttributeName as NSAttributedString.Key: font,
                                  kCTForegroundColorAttributeName as NSAttributedString.Key: foreground,
                                  kCTKernAttributeName as NSAttributedString.Key: layer.letterSpacing * videoWidth / 1080], range: full)
        let alignment: CTTextAlignment = switch layer.alignment {
        case .left: .left
        case .center: .center
        case .right: .right
        }
        var lineSpace = CGFloat(layer.lineSpacing * videoWidth / 1080)
        var aligned = alignment
        let paragraph = withUnsafePointer(to: &aligned) { alignmentPointer in
            withUnsafePointer(to: &lineSpace) { spacingPointer in
                let settings = [
                    CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: alignmentPointer),
                    CTParagraphStyleSetting(spec: .lineSpacingAdjustment, valueSize: MemoryLayout<CGFloat>.size, value: spacingPointer)
                ]
                return settings.withUnsafeBufferPointer { CTParagraphStyleCreate($0.baseAddress, $0.count) }
            }
        }
        attributed.addAttribute(kCTParagraphStyleAttributeName as NSAttributedString.Key, value: paragraph, range: full)
        let stroke = layer.effect == .outline || layer.effect == .neon ? max(layer.strokeWidth, 3) : layer.strokeWidth
        if stroke > 0 {
            attributed.addAttribute(kCTStrokeWidthAttributeName as NSAttributedString.Key, value: -stroke, range: full)
            attributed.addAttribute(kCTStrokeColorAttributeName as NSAttributedString.Key, value: color(layer.color, alpha: 1), range: full)
        }
        let ns = text as NSString
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: .byComposedCharacterSequences) { substring, range, _, _ in
            guard let substring, let fallback = FontLibrary.fallback(for: substring, selected: layer.fontChoice, size: fontSize) else { return }
            attributed.addAttribute(kCTFontAttributeName as NSAttributedString.Key, value: fallback, range: range)
        }
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let maxWidth = max(120, videoWidth * 0.88)
        let suggested = CTFramesetterSuggestFrameSizeWithConstraints(framesetter, CFRange(location: 0, length: 0), nil,
                                                                      CGSize(width: maxWidth, height: .greatestFiniteMagnitude), nil)
        let pad = max(12, fontSize * 0.38)
        let width = min(Int(maxWidth + 2 * pad), max(1, Int(ceil(suggested.width + 2 * pad))))
        let height = min(2048, max(1, Int(ceil(suggested.height + 2 * pad))))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let backgroundOpacity = layer.effect == .highlight ? max(layer.backgroundOpacity, 0.75) : layer.backgroundOpacity
        if backgroundOpacity > 0 {
            context.setFillColor(color(layer.backgroundColor, alpha: backgroundOpacity))
            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            if layer.roundedBackground { context.addPath(CGPath(roundedRect: rect, cornerWidth: pad * 0.7, cornerHeight: pad * 0.7, transform: nil)) }
            else { context.addRect(rect) }
            context.fillPath()
        }
        if layer.shadow || layer.effect == .shadow || layer.effect == .glow || layer.effect == .neon {
            let glow = layer.effect == .glow || layer.effect == .neon
            context.setShadow(offset: glow ? .zero : CGSize(width: 2, height: -2), blur: glow ? fontSize * 0.3 : fontSize * 0.12,
                              color: glow ? foreground : CGColor(gray: 0, alpha: 0.8))
        }
        let path = CGPath(rect: CGRect(x: pad, y: pad, width: CGFloat(width) - 2 * pad,
                                       height: CGFloat(height) - 2 * pad), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
        CTFrameDraw(frame, context)
        return context.makeImage()
    }

    private func color(_ hex: String, alpha: Double) -> CGColor {
        let raw = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let value = UInt64(raw, radix: 16) ?? 0xFFFFFF
        return CGColor(red: CGFloat((value >> 16) & 255) / 255,
                       green: CGFloat((value >> 8) & 255) / 255,
                       blue: CGFloat(value & 255) / 255, alpha: alpha)
    }
}
