import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

/// Compare screenshots against the frame decoded independently at each requested time.
/// iPhone 18 Pro simulator screenshots use 3 pixels per point. The screen rect is
/// captured by XCUITest; the bottom quarter containing playback chrome is excluded.
@main struct VerifyAlternatingVFRFrames {
    static func pixels(_ image: CGImage) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 64 * 48 * 4)
        let context = CGContext(data: &bytes, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 64 * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 48))
        return bytes
    }
    static func main() async throws {
        let arguments = CommandLine.arguments
        guard arguments.count >= 4 && arguments.count.isMultiple(of: 2) else { fatalError("source (screenshot time)+") }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: arguments[1])))
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        var failures = 0
        for i in stride(from: 2, to: arguments.count, by: 2) {
            let target = Double(arguments[i + 1])!
            let frame = try await generator.image(at: CMTime(seconds: target, preferredTimescale: 60000))
            let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[i]) as CFURL, nil)!
            let screenshot = CGImageSourceCreateImageAtIndex(source, 0, nil)!
            guard let display = screenshot.cropping(to: CGRect(x: 183, y: 479, width: 840, height: 630)),
                  let reference = frame.image.cropping(to: CGRect(x: 0, y: 0, width: frame.image.width, height: frame.image.height * 3 / 4)) else { fatalError("crop") }
            let a = pixels(display), b = pixels(reference)
            var histogram = [Int](repeating: 0, count: 256), total = 0
            for offset in stride(from: 0, to: a.count, by: 4) { for channel in 0..<3 {
                let difference = abs(Int(a[offset + channel]) - Int(b[offset + channel]))
                total += difference; histogram[difference] += 1
            }}
            let count = 64 * 48 * 3
            var n = 0, p95 = 255
            for (value, amount) in histogram.enumerated() { n += amount; if n >= count * 95 / 100 { p95 = value; break } }
            let mae = Double(total) / Double(count)
            print("target=\(target) sourceFrame=\(frame.actualTime.seconds) mae=\(mae) p95=\(p95)")
            if mae > 12 || p95 > 35 { failures += 1 }
        }
        print("SCREEN_COMPARISON failures=\(failures) total=\((arguments.count - 2)/2)")
        guard failures == 0 else { fatalError("Displayed content differs from target source frame") }
    }
}
