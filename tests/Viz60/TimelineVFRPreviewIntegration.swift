import AVFoundation
import Combine
import CoreMedia
import Foundation

@main struct TimelineVFRPreviewIntegration {
    @MainActor static func main() async throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let item = AVPlayerItem(asset: asset)
        let preview = TimelineStillPreview()
        let segment = CMTimeRange(start: .zero, duration: duration)
        let clip = UUID()
        for (target, expected) in [(0.1, 0.0), (0.7, 0.5), (1.2, 0.5), (1.5, 1.4), (1.9, 1.6), (2.8, 2.5)] {
            let start = ContinuousClock.now
            preview.request(item: item, time: CMTime(seconds: target, preferredTimescale: 600), segment: segment,
                            clip: clip, sourceURL: url, sourceStart: .zero, isStill: false)
            for await state in preview.$state.values {
                if state == .failed { fatalError("Frame request failed at \(target)") }
                if state == .submitted {
                    guard let actual = preview.submittedTime, abs(actual - expected) < 0.001,
                          preview.submittedClip == clip, preview.image != nil else { fatalError("Incorrect VFR frame") }
                    print("target=\(target) expected=\(expected) submitted=\(actual) elapsed=\(start.duration(to: .now))")
                    break
                }
            }
        }
        let missing = url.deletingLastPathComponent().appendingPathComponent("viz60-missing-source-\(UUID().uuidString).mp4")
        let target = CMTime(seconds: 1.2, preferredTimescale: 600)
        preview.request(item: item, time: target, segment: segment, clip: clip, sourceURL: missing, sourceStart: .zero, isStill: false)
        for await state in preview.$state.values {
            if state == .submitted { fatalError("Missing source must not submit a frame") }
            if state == .failed { break }
        }
        preview.request(item: item, time: target, segment: segment, clip: clip, sourceURL: url, sourceStart: .zero, isStill: false)
        for await state in preview.$state.values {
            if state == .failed { fatalError("Valid request did not recover") }
            if state == .submitted {
                guard abs((preview.submittedTime ?? -1) - 0.5) < 0.001 else { fatalError("Incorrect recovery frame") }
                break
            }
        }
        print("PASS missing source failure and retry")
        print("PASS VFR preview frame selection")
    }
}
