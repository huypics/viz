import AVFoundation
import CoreGraphics
import Foundation

/// Synthetic portrait then landscape clips on a 320x180 canvas: the portrait
/// must have black side bars and the landscape must occupy the side regions.
@main struct VerifyLandscapeCanvas {
    static func main() async throws {
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let track = try await asset.loadTracks(withMediaType: .video)[0]
        guard try await track.load(.naturalSize) == CGSize(width: 320, height: 180) else { fatalError("Canvas dimensions") }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        for (index, time) in [1.0, 4.0].enumerated() {
            let image = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 600)).image
            var bytes = [UInt8](repeating: 0, count: 32 * 18 * 4)
            let context = CGContext(data: &bytes, width: 32, height: 18, bitsPerComponent: 8, bytesPerRow: 32 * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: 32, height: 18))
            func mean(_ columns: Range<Int>) -> Double {
                var sum = 0
                for y in 0..<18 { for x in columns { let i = (y * 32 + x) * 4; sum += Int(bytes[i]) + Int(bytes[i+1]) + Int(bytes[i+2]) } }
                return Double(sum) / Double(columns.count * 18 * 3)
            }
            let left = mean(1..<6), center = mean(13..<19), right = mean(26..<31)
            print("time=\(time) left=\(left) center=\(center) right=\(right)")
            if index == 0 { guard left < 5 && right < 5 && center > 15 else { fatalError("Portrait fit") } }
            else { guard left > 10 && center > 15 && right > 10 else { fatalError("Landscape fit") } }
        }
        print("PASS portrait and landscape aspect-fit on 16:9 canvas")
    }
}
