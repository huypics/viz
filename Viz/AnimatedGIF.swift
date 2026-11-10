import Foundation
import ImageIO

enum AnimatedGIFError: LocalizedError {
    case invalid
    var errorDescription: String? { "This GIF could not be opened. Choose an animated GIF from Files or Photos." }
}

/// ImageIO keeps the compressed GIF; only requested frames are decoded. Frame timing is
/// measured from the layer start, so preview and export sample the same image at any time.
nonisolated final class AnimatedGIF: @unchecked Sendable {
    private let source: CGImageSource
    private let boundaries: [Double]
    let duration: Double
    let frameCount: Int
    private let cache = NSCache<NSNumber, CGImageBox>()

    init(data: Data) throws {
        guard data.count <= 20_000_000,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == "com.compuserve.gif" else { throw AnimatedGIFError.invalid }
        let count = CGImageSourceGetCount(source)
        guard count > 1 && count <= 300 else { throw AnimatedGIFError.invalid }
        var ends: [Double] = []
        var elapsed = 0.0
        for index in 0..<count {
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            let values = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let raw = (values?[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
                ?? (values?[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue ?? 0.1
            elapsed += max(0.02, min(10, raw))
            ends.append(elapsed)
        }
        guard elapsed.isFinite, elapsed > 0 else { throw AnimatedGIFError.invalid }
        self.source = source
        self.boundaries = ends
        self.duration = elapsed
        self.frameCount = count
        cache.totalCostLimit = 24 * 1024 * 1024
    }

    func frame(at elapsed: Double, loop: Bool) -> CGImage? {
        let time = loop ? max(0, elapsed).truncatingRemainder(dividingBy: duration) : min(max(0, elapsed), duration - 0.0001)
        let index = boundaries.firstIndex { time < $0 } ?? frameCount - 1
        let key = NSNumber(value: index)
        if let image = cache.object(forKey: key)?.image { return image }
        guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { return nil }
        cache.setObject(CGImageBox(image), forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }
}

nonisolated private final class CGImageBox: NSObject {
    let image: CGImage
    init(_ image: CGImage) { self.image = image }
}
