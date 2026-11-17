import AVFoundation
import CoreGraphics
import Foundation

/// Compare final output to a separately retained, OCR-verified rendering of the
/// same fixture and editing state. This checks regression of the rendered glyphs,
/// not whether an arbitrary font/text string is semantically correct.
@main struct CompareOverlayReference {
    static func pixels(_ image: CGImage) -> [UInt8] {
        var result = [UInt8](repeating: 0, count: 320 * 320 * 4)
        let context = CGContext(data: &result, width: 320, height: 320, bitsPerComponent: 8,
                                bytesPerRow: 320 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: 320, height: 320))
        return result
    }
    static func main() async throws {
        guard CommandLine.arguments.count == 3 else { fatalError("Expected reference and candidate exports") }
        let generators = CommandLine.arguments.dropFirst().map { path in
            AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: path)))
        }
        for generator in generators {
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
        }
        // Declared before measurement: one 30-fps frame timestamp tolerance,
        // RGB MAE <= 3/255 and p95 <= 10/255 in each text-bearing region.
        for time in [0.5, 1.5] {
            let requested = CMTime(seconds: time, preferredTimescale: 60000)
            let reference = try await generators[0].image(at: requested)
            let actual = try await generators[1].image(at: requested)
            guard abs(reference.actualTime.seconds - actual.actualTime.seconds) <= 1.0 / 30.0 else { fatalError("Timestamp mismatch") }
            let a = pixels(reference.image), b = pixels(actual.image)
            for (label, rows) in [("upper", 32..<104), ("lower", 216..<288)] {
                var histogram = [Int](repeating: 0, count: 256), sum = 0, count = 0
                for y in rows { for x in 190..<320 { for channel in 0..<3 {
                    let i = (y * 320 + x) * 4 + channel
                    let difference = abs(Int(a[i]) - Int(b[i]))
                    histogram[difference] += 1; sum += difference; count += 1
                } } }
                var cumulative = 0, p95 = 255
                for (value, frequency) in histogram.enumerated() {
                    cumulative += frequency
                    if cumulative >= count * 95 / 100 { p95 = value; break }
                }
                let mean = Double(sum) / Double(count)
                print("time=\(time) region=\(label) reference=\(reference.actualTime.seconds) actual=\(actual.actualTime.seconds) mae=\(mean) p95=\(p95)")
                guard mean <= 3 && p95 <= 10 else { fatalError("Text-bearing region differs from reference") }
            }
        }
        print("PASS fixture-specific text-bearing raster regions match the OCR-verified reference")
    }
}
