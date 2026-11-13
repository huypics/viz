import AVFoundation
import Combine
import CoreMedia
import Foundation

@main struct TimelineStillPreviewIntegration {
    @MainActor static func main() async throws {
        let sourceURL = URL(fileURLWithPath: CommandLine.arguments[1])
        let asset = AVURLAsset(url: sourceURL)
        let duration = try await asset.load(.duration)
        let item = AVPlayerItem(asset: asset)
        let range = CMTimeRange(start: .zero, duration: duration)
        let preview = TimelineStillPreview()
        let clip = UUID()
        var latencies: [Double] = []
        func settle(_ target: CMTime) async {
            for await state in preview.$state.values {
                if state == .submitted {
                    precondition(preview.image != nil && preview.submittedTime != nil)
                    precondition(preview.submittedClip == clip)
                    precondition(abs(preview.submittedTime! - target.seconds) <= 1.0 / 30.0)
                    return
                }
                precondition(state != .failed, "Frame request failed")
            }
        }
        for index in 0..<200 {
            let target = CMTime(seconds: index.isMultiple(of: 2) ? 0.5 : 1.5, preferredTimescale: 600)
            let start = ContinuousClock.now
            preview.request(item: item, time: target, segment: range, clip: clip, sourceURL: sourceURL, sourceStart: .zero, isStill: false)
            await settle(target)
            let duration = start.duration(to: .now).components
            latencies.append(Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15)
        }
        var final = CMTime.zero
        for index in 0..<100 {
            final = CMTime(seconds: index.isMultiple(of: 2) ? 0.5 : 1.5, preferredTimescale: 600)
            preview.request(item: item, time: final, segment: range, clip: clip, sourceURL: sourceURL, sourceStart: .zero, isStill: false)
            await Task.yield()
        }
        await settle(final)
        latencies.sort()
        print("PASS 200 sequential and 100 interleaved generator requests; final submitted timestamps matched")
        print("host_submission_ms median=\(latencies[latencies.count/2]) p95=\(latencies[latencies.count*95/100]) max=\(latencies.last!)")
    }
}
