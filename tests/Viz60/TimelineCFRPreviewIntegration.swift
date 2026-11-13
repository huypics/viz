import AVFoundation
import Combine
import CoreMedia
import Foundation

@main struct TimelineCFRPreviewIntegration {
    @MainActor static func main() async throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let fps = Int32(CommandLine.arguments[2])!
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let item = AVPlayerItem(asset: asset), clip = UUID()
        let preview = TimelineStillPreview()
        let target = CMTime(value: 7, timescale: fps * 4)
        preview.request(item: item, time: target, segment: CMTimeRange(start: .zero, duration: duration), clip: clip,
                        sourceURL: url, sourceStart: .zero, isStill: false)
        for await state in preview.$state.values {
            if state == .failed { fatalError("Preview failed at \(fps) fps") }
            if state == .submitted {
                guard let actual = preview.submittedTime, abs(actual - 1.0 / Double(fps)) < 0.001,
                      preview.submittedClip == clip, preview.image != nil else { fatalError("Wrong frame at \(fps) fps") }
                print("PASS \(fps) fps target=\(target.seconds) submitted=\(actual)")
                return
            }
        }
    }
}
