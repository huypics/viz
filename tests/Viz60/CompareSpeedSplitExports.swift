import AVFoundation
import CoreGraphics
import Foundation

/// Compare independently exported split/unsplit synthetic timelines at aligned
/// timestamps, including both sides of the split. Predeclared RGB limits are
/// MAE <= 15 and p95 <= 35/255; timestamps differ by at most one 30 fps frame.
@main struct CompareSpeedSplitExports {
    static func pixels(_ image: CGImage) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: 80 * 45 * 4)
        let context = CGContext(data: &data, width: 80, height: 45, bitsPerComponent: 8, bytesPerRow: 80 * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: 80, height: 45)); return data
    }
    static func main() async throws {
        let a = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1])))
        let b = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2])))
        for generator in [a, b] { generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero }
        for time in [0.4, 0.46, 0.51, 0.6, 1.0, 1.2] {
            let target = CMTime(seconds: time, preferredTimescale: 60000)
            let first = try await a.image(at: target), second = try await b.image(at: target)
            guard abs(first.actualTime.seconds - second.actualTime.seconds) <= 1.0 / 30 + 0.002 else { fatalError("Timestamp mismatch") }
            let x = pixels(first.image), y = pixels(second.image)
            var histogram = [Int](repeating: 0, count: 256), sum = 0
            for i in stride(from: 0, to: x.count, by: 4) { for c in 0..<3 { let d = abs(Int(x[i+c]) - Int(y[i+c])); histogram[d] += 1; sum += d } }
            let count = 80 * 45 * 3, threshold = count * 95 / 100
            var cumulative = 0, p95 = 255
            for (value, amount) in histogram.enumerated() { cumulative += amount; if cumulative >= threshold { p95 = value; break } }
            let mae = Double(sum) / Double(count)
            print("requested=\(time) split=\(first.actualTime.seconds) unsplit=\(second.actualTime.seconds) mae=\(mae) p95=\(p95)")
            guard mae <= 15, p95 <= 35 else { fatalError("Speed split changes video content") }
        }
        print("PASS speed split/unsplit decoded frame comparison")
    }
}
