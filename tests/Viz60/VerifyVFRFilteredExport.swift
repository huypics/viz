import AVFoundation
import CoreGraphics
import Foundation

/// Fixture is five successively brighter frames, with the shortest lasting
/// 0.2 s. Require the filtered export to retain their order and short frame.
@main struct VerifyVFRFilteredExport {
    static func main() async throws {
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let track = try await asset.loadTracks(withMediaType: .video)[0]
        let rate = try await track.load(.nominalFrameRate)
        guard rate >= 4.99 else { fatalError("Output cadence too low: \(rate)") }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        var means: [Double] = []
        for requested in [0.7, 1.5, 1.7, 2.7] {
            let result = try await generator.image(at: CMTime(seconds: requested, preferredTimescale: 600))
            var data = [UInt8](repeating: 0, count: 4)
            let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(result.image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            let mean = Double(Int(data[0]) + Int(data[1]) + Int(data[2])) / 3
            means.append(mean)
            print("request=\(requested) actual=\(result.actualTime.seconds) mean=\(mean)")
        }
        for pair in zip(means, means.dropFirst()) { guard pair.1 - pair.0 >= 10 else { fatalError("Missing or reordered VFR frame") } }
        print("PASS filtered VFR output cadence=\(rate) and short frame order")
    }
}
