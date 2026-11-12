import SwiftUI
import AVFoundation

/// The cache is bounded; sample identity depends on the source range, not view width or drag state.
@MainActor final class TimelineThumbnailCache {
    static let shared = TimelineThumbnailCache()
    private let cache = NSCache<NSString, UIImage>()
    private init() { cache.countLimit = 160; cache.totalCostLimit = 32 * 1024 * 1024 }
    func images(url: URL, start: CMTime, duration: CMTime) async -> [UIImage] {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 144, height: 144)
        generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 30)
        generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 30)
        return await withTaskCancellationHandler {
            var result: [UIImage] = []
            for index in 0..<8 {
                guard !Task.isCancelled else { break }
                let key = "\(url.lastPathComponent)|\(start.value)/\(start.timescale)|\(duration.value)/\(duration.timescale)|\(index)" as NSString
                if let image = cache.object(forKey: key) { result.append(image); continue }
                let sample = CMTimeAdd(start, CMTimeMultiplyByFloat64(duration, multiplier: (Double(index) + 0.5) / 8))
                do {
                    let frame = try await generator.image(at: sample).image
                    guard !Task.isCancelled else { break }
                    let image = UIImage(cgImage: frame)
                    cache.setObject(image, forKey: key, cost: frame.bytesPerRow * frame.height)
                    result.append(image)
                } catch { if Task.isCancelled { break } }
            }
            return result
        } onCancel: { generator.cancelAllCGImageGeneration() }
    }
}
struct TimelineThumbnailStrip: View {
    let url: URL
    let start: CMTime
    let duration: CMTime
    @State private var frames: [UIImage] = []
    private var key: String { "\(url.lastPathComponent)|\(start.value)/\(start.timescale)|\(duration.value)/\(duration.timescale)" }
    var body: some View {
        GeometryReader { geo in
            let visibleCount = min(frames.count, max(1, Int(geo.size.width / 45)))
            HStack(spacing: 0) {
                ForEach(0..<visibleCount, id: \.self) { index in
                    let frame = frames[min(frames.count - 1, index * frames.count / max(visibleCount, 1))]
                    Image(uiImage: frame).resizable().aspectRatio(contentMode: .fit)
                        .frame(width: geo.size.width / CGFloat(max(visibleCount, 1)), height: geo.size.height)
                        .background(Color.black)
                }
            }
        }
        .clipped().allowsHitTesting(false)
        .task(id: key) {
            frames = []
            let loaded = await TimelineThumbnailCache.shared.images(url: url, start: start, duration: duration)
            guard !Task.isCancelled else { return }
            frames = loaded
        }
    }
}
