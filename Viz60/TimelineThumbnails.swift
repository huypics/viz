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
    var phase: Double = 0
    @State private var frames: [UIImage] = []
    private var key: String { "\(url.lastPathComponent)|\(start.value)/\(start.timescale)|\(duration.value)/\(duration.timescale)" }
    var body: some View {
        GeometryReader { geo in
            let sourceAspect = frames.first.map { $0.size.width / max($0.size.height, 1) } ?? 1
            let cellWidth = max(24, geo.size.height * sourceAspect)
            let visibleCount = max(1, Int(ceil(geo.size.width / cellWidth)))
            let normalizedPhase = phase.isFinite ? phase - floor(phase) : 0
            let framePhase = Int((phase.isFinite ? phase : 0).rounded(.down))
            let pixelPhase = CGFloat(normalizedPhase) * cellWidth
            HStack(spacing: 0) {
                ForEach(-1..<(visibleCount + 2), id: \.self) { index in
                    if !frames.isEmpty {
                        let wrapped = ((index + framePhase) % frames.count + frames.count) % frames.count
                        let frame = frames[wrapped]
                        Image(uiImage: frame).resizable().aspectRatio(contentMode: .fill)
                            .frame(width: cellWidth, height: geo.size.height)
                            .background(Color.black.opacity(0.28))
                    }
                }
            }
            .offset(x: -cellWidth + pixelPhase)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .clipped().allowsHitTesting(false)
        .task(id: key) {
            // Keep the last useful filmstrip visible during a trim drag. The
            // source interval changes continuously; wait for the gesture to
            // settle briefly before asking AVFoundation for a new set.
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }
            let loaded = await TimelineThumbnailCache.shared.images(url: url, start: start, duration: duration)
            guard !Task.isCancelled else { return }
            frames = loaded
        }
    }
}
