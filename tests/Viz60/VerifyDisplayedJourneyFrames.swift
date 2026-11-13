import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

/// Fixture-specific screen crop, excluding the bottom 25% containing playback
/// chrome. Before comparison: mean RGB error <= 12, p95 <= 35, timestamp <= 36 ms.
@main struct VerifyDisplayedJourneyFrames {
    static func pixels(_ image: CGImage, width: Int, height: Int) -> [UInt8] {
        var values = [UInt8](repeating: 0, count: width * height * 4)
        let ctx = CGContext(data: &values, width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return values
    }
    static func main() async throws {
        let export = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let generator = AVAssetImageGenerator(asset: export)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        let cases: [(String, Double)] = [(CommandLine.arguments[2], 1.405), (CommandLine.arguments[3], 4.754),
                                         (CommandLine.arguments[4], 8.103), (CommandLine.arguments[5], 10.345)]
        for (path, time) in cases {
            let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
            let screen = CGImageSourceCreateImageAtIndex(source, 0, nil)!
            // XCUITest reported (122.33, 137, 157.33, 280.33) points; device scale is 3.
            guard let crop = screen.cropping(to: CGRect(x: 367, y: 411, width: 472, height: 630)) else { fatalError("Screen crop") }
            let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
            guard abs(frame.actualTime.seconds - time) <= 0.036,
                  let reference = frame.image.cropping(to: CGRect(x: 0, y: 0, width: frame.image.width,
                                                                  height: frame.image.height * 3 / 4)) else { fatalError("Timestamp or export crop") }
            let a = pixels(crop, width: 180, height: 240), b = pixels(reference, width: 180, height: 240)
            var errors = [Int](repeating: 0, count: 256), total = 0
            for i in stride(from: 0, to: a.count, by: 4) { for channel in 0..<3 {
                let difference = abs(Int(a[i + channel]) - Int(b[i + channel])); total += difference; errors[difference] += 1
            }}
            let count = 180 * 240 * 3, threshold = count * 95 / 100
            var cumulative = 0, p95 = 255
            for (value, amount) in errors.enumerated() { cumulative += amount; if cumulative >= threshold { p95 = value; break } }
            let mae = Double(total) / Double(count)
            print("requested=\(time) export=\(frame.actualTime.seconds) mae=\(mae) p95=\(p95)")
            guard mae <= 12 && p95 <= 35 else { fatalError("Displayed frame differs from export") }
        }
        print("PASS displayed preview crop versus decoded export")
    }
}
