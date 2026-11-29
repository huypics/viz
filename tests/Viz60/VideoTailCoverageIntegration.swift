import AVFoundation
import Foundation

/// Supply a camera movie whose audio extends beyond its video track.
@main struct VideoTailCoverageIntegration {
    static func main() async throws {
        let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let duration = try await source.load(.duration)
        let track = try await source.loadTracks(withMediaType: .video)[0]
        let range = try await track.load(.timeRange)
        guard CMTimeCompare(duration, range.end) > 0 else { fatalError("Expected an audio-tail fixture") }
        for speed in [1.0, 2.0] {
            let clip = TimelineClip(url: source.url, sourceRange: CMTimeRange(start: .zero, duration: duration), speed: speed)
            let built = try await TimelineEngine.build(clips: [clip], audio: [])
            let video = try await built.asset.loadTracks(withMediaType: .video)[0]
            let segments = try await video.load(.segments)
            guard segments.allSatisfy({ !$0.isEmpty }) else { fatalError("Video tail contains an empty segment") }
            let expected = duration.seconds / speed
            guard abs(built.duration.seconds - expected) < 0.0001 else { fatalError("Project timing changed") }
            let generator = AVAssetImageGenerator(asset: built.asset)
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            let time = CMTime(seconds: expected - 0.005, preferredTimescale: 60000)
            let frame = try await generator.image(at: time)
            guard frame.image.width > 0 else { fatalError("Missing held tail frame") }
            print("PASS speed=\(speed) duration=\(built.duration.seconds) tailFrame=\(frame.actualTime.seconds) segments=\(segments.count)")
        }
    }
}
