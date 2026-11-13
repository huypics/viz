import Foundation
import AVFoundation
import CoreGraphics
import ImageIO
import MetalPetal
import UIKit

/// Immutable layer instructions share bounded decoded resources across preview
/// drafts and export. The backing lock protects concurrent compositor requests.
final class VisualOverlayResource {
    enum OverlayError: LocalizedError {
        case invalid, unavailable, unsupportedColorOrFormat, limits
        var errorDescription: String? {
            switch self {
            case .invalid: return "Invalid overlay."
            case .unavailable: return "The overlay image could not be decoded."
            case .unsupportedColorOrFormat: return "This overlay format or wide-gamut color is not supported. Use an SDR PNG, JPEG or GIF."
            case .limits: return "The overlay exceeds the supported image dimensions or animation frame count."
            }
        }
    }
    let layer: ProjectOverlay
    private final class Backing {
        var source: CGImageSource?
        var textImage: MTIImage?
        var frameDurations: [Int64] = []
        var totalTicks: Int64 = 0
        /// Nil means no loop extension; zero means infinite; positive values are repeats after the first play.
        var repeatCount: Int?
        var frames: [Int: MTIImage] = [:]
        var order: [Int] = []
        let lock = NSLock()
    }
    private let backing: Backing

    init(_ layer: ProjectOverlay, directory: URL) throws {
        self.layer = layer
        backing = Backing()
        try Self.validate(layer)
        switch layer.content {
        case .text:
            guard !layer.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, layer.value.count <= 500 else { throw OverlayError.invalid }
            let weight: UIFont.Weight
            switch layer.weight ?? "semibold" { case "regular": weight = .regular; case "semibold": weight = .semibold; case "bold": weight = .bold; default: throw OverlayError.invalid }
            let font: UIFont
            switch layer.font ?? "system" {
            case "system": font = .systemFont(ofSize: 56, weight: weight)
            case "monospaced": font = .monospacedSystemFont(ofSize: 56, weight: weight)
            case "serif":
                guard let descriptor = UIFont.systemFont(ofSize: 56, weight: weight).fontDescriptor.withDesign(.serif) else { throw OverlayError.unavailable }
                font = UIFont(descriptor: descriptor, size: 56)
            default: throw OverlayError.invalid
            }
            let color: UIColor
            switch layer.color ?? "white" {
            case "white": color = .white
            case "black": color = .black
            case "red": color = UIColor(red: 1, green: 0, blue: 0, alpha: 1)
            case "yellow": color = UIColor(red: 1, green: 1, blue: 0, alpha: 1)
            case "blue": color = UIColor(red: 0, green: 0.4, blue: 1, alpha: 1)
            default: throw OverlayError.invalid
            }
            let paragraph = NSMutableParagraphStyle()
            switch layer.alignment ?? "center" { case "left": paragraph.alignment = .left; case "center": paragraph.alignment = .center; case "right": paragraph.alignment = .right; default: throw OverlayError.invalid }
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
            let bounds = (layer.value as NSString).boundingRect(with: CGSize(width: 960, height: 800), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil).integral
            guard bounds.width <= 992, bounds.height <= 832 else { throw OverlayError.limits }
            let size = CGSize(width: max(1, min(1024, bounds.width + 32)), height: max(1, min(864, bounds.height + 32)))
            let format = UIGraphicsImageRendererFormat.default(); format.scale = 1; format.opaque = false
            let renderer = UIGraphicsImageRenderer(size: size, format: format)
            let image = renderer.image { _ in (layer.value as NSString).draw(in: CGRect(x: 16, y: 16, width: size.width - 32, height: size.height - 32), withAttributes: attrs) }
            guard let cg = image.cgImage else { throw OverlayError.unavailable }
            backing.textImage = MTIImage(cgImage: cg, isOpaque: false)
        case .image:
            guard !layer.value.contains("/"), !layer.value.contains(".."),
                  let decoded = CGImageSourceCreateWithURL(directory.appendingPathComponent(layer.value) as CFURL, nil) else { throw OverlayError.unavailable }
            guard let type = CGImageSourceGetType(decoded) as String?, ["public.png", "public.jpeg", "com.compuserve.gif"].contains(type) else { throw OverlayError.unsupportedColorOrFormat }
            let count = CGImageSourceGetCount(decoded)
            guard count > 0 else { throw OverlayError.unavailable }
            guard count <= 500 else { throw OverlayError.limits }
            backing.source = decoded
            let global = CGImageSourceCopyProperties(decoded, nil) as? [CFString: Any]
            let gifProperties = global?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            if let number = gifProperties?[kCGImagePropertyGIFLoopCount] as? NSNumber {
                guard (0...65535).contains(number.intValue) else { throw OverlayError.invalid }
                backing.repeatCount = number.intValue
            }
            for index in 0..<count {
                let props = CGImageSourceCopyPropertiesAtIndex(decoded, index, nil) as? [CFString: Any]
                if let width = props?[kCGImagePropertyPixelWidth] as? NSNumber,
                   let height = props?[kCGImagePropertyPixelHeight] as? NSNumber {
                    guard width.intValue > 0, height.intValue > 0, width.intValue <= 16384, height.intValue <= 16384 else { throw OverlayError.limits }
                }
                let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
                let raw = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue ?? (gif?[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue ?? 0.1
                guard raw.isFinite, raw > 0, raw <= 655.35 else { throw OverlayError.invalid }
                let ticks = Int64((raw * 60000).rounded())
                guard ticks > 0 else { throw OverlayError.invalid }
                backing.frameDurations.append(ticks); backing.totalTicks += ticks
            }
            _ = try image(at: layer.start.time)
        }
    }
    private static func validate(_ layer: ProjectOverlay) throws {
        guard layer.x.isFinite, layer.y.isFinite, (0...1).contains(layer.x), (0...1).contains(layer.y), layer.width.isFinite, layer.width > 0, layer.width <= 2,
              layer.rotation.isFinite, layer.opacity.isFinite, (0...1).contains(layer.opacity),
              (layer.fadeIn ?? 0).isFinite, (layer.fadeIn ?? 0) >= 0,
              (layer.fadeOut ?? 0).isFinite, (layer.fadeOut ?? 0) >= 0,
              (layer.textScale ?? 1).isFinite, (0.5...2).contains(layer.textScale ?? 1),
              layer.start.time.isNumeric, layer.duration.time.isNumeric,
              (layer.sourceOffset?.time ?? .zero).isNumeric,
              CMTimeCompare(layer.start.time, .zero) >= 0, CMTimeCompare(layer.duration.time, .zero) > 0 else { throw OverlayError.invalid }
    }
    private init(layer: ProjectOverlay, backing: Backing) {
        self.layer = layer
        self.backing = backing
    }
    /// Only use this for layers with identical media/text appearance.
    func withLayer(_ layer: ProjectOverlay) throws -> VisualOverlayResource {
        try Self.validate(layer)
        return VisualOverlayResource(layer: layer, backing: backing)
    }
    func opacity(at time: CMTime) -> Float {
        let elapsed = max(0, CMTimeSubtract(time, layer.start.time).seconds)
        let remaining = max(0, CMTimeSubtract(CMTimeAdd(layer.start.time, layer.duration.time), time).seconds)
        let half = layer.duration.time.seconds / 2
        let fadeIn = min(layer.fadeIn ?? 0, half), fadeOut = min(layer.fadeOut ?? 0, half)
        let entrance = fadeIn > 0 ? min(1, elapsed / fadeIn) : 1
        let exit = fadeOut > 0 ? min(1, remaining / fadeOut) : 1
        return Float(layer.opacity * min(entrance, exit))
    }
    func image(at time: CMTime) throws -> MTIImage {
        backing.lock.lock(); defer { backing.lock.unlock() }
        if let textImage = backing.textImage { return textImage }
        guard let source = backing.source, backing.totalTicks > 0 else { throw OverlayError.unavailable }
        let relative = CMTimeConvertScale(CMTimeAdd(CMTimeSubtract(time, layer.start.time), layer.sourceOffset?.time ?? .zero), timescale: 60000, method: .roundTowardZero).value
        let completed: Bool
        if relative < 0 || backing.repeatCount == 0 { completed = false }
        else { completed = relative >= backing.totalTicks * Int64((backing.repeatCount ?? 0) + 1) }
        var position = completed ? backing.totalTicks - 1 : ((relative % backing.totalTicks) + backing.totalTicks) % backing.totalTicks
        var index = 0
        while index + 1 < backing.frameDurations.count && position >= backing.frameDurations[index] { position -= backing.frameDurations[index]; index += 1 }
        if let cached = backing.frames[index] { return cached }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1024]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else { throw OverlayError.unavailable }
        if let colorSpace = cg.colorSpace, colorSpace.isWideGamutRGB { throw OverlayError.unsupportedColorOrFormat }
        let image = MTIImage(cgImage: cg, isOpaque: false)
        backing.frames[index] = image; backing.order.append(index)
        if backing.order.count > 2 { backing.frames.removeValue(forKey: backing.order.removeFirst()) }
        return image
    }
}
