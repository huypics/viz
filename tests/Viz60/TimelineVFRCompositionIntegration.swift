import AVFoundation
import Combine
import CoreMedia
import CoreGraphics
import Foundation
import Darwin

@main struct TimelineVFRCompositionIntegration {
    @MainActor static func main() async throws {
        setbuf(stdout, nil)
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        func t(_ value: Double) -> CMTime { CMTime(seconds: value, preferredTimescale: 600) }
        let source = AVURLAsset(url: url)
        let track = try await source.loadTracks(withMediaType: .video)[0]
        let composition = AVMutableComposition()
        let output = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
        try output.insertTimeRange(CMTimeRange(start: t(0.5), duration: t(2)), of: track, at: .zero)
        let item = AVPlayerItem(asset: composition)
        let preview = TimelineStillPreview()
        let segment = CMTimeRange(start: .zero, duration: t(2))
        let id = UUID()
        let reference = AVAssetImageGenerator(asset: source)
        reference.requestedTimeToleranceBefore = .zero; reference.requestedTimeToleranceAfter = .zero
        func pixel(_ image: CGImage) -> [Int] {
            var data = [UInt8](repeating: 0, count: 4)
            let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return data.prefix(3).map(Int.init)
        }
        for (target, expectedSource) in [(0.2, 0.5), (0.7, 0.5), (1.0, 1.4), (1.4, 1.6)] {
            let sourceFrame = try await reference.image(at: t(target + 0.5))
            guard abs(sourceFrame.actualTime.seconds - expectedSource) < 0.001 else { fatalError("Wrong reference frame") }
            preview.request(item: item, time: t(target), segment: segment, clip: id,
                            sourceURL: url, sourceStart: t(0.5), isStill: false)
            for await state in preview.$state.values {
                if state == .failed { fatalError("Composition request failed at \(target)") }
                if state == .submitted {
                    guard let actual = preview.submittedTime, let image = preview.image,
                          preview.submittedClip == id else { fatalError("Missing trimmed VFR frame") }
                    let difference = zip(pixel(image), pixel(sourceFrame.image)).map { abs($0 - $1) }.max()!
                    print("target=\(target) expectedSource=\(expectedSource) submitted=\(actual) maxChannelDifference=\(difference)")
                    guard difference <= 5 else { fatalError("Incorrect trimmed VFR image") }
                    break
                }
            }
        }
        print("PASS trimmed VFR composition source-time mapping")
    }
}
