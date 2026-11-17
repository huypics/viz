import AVFoundation
import CoreGraphics
import Foundation

@main struct VerifyOverlayTextExport {
    static func pixels(_ image: CGImage) -> [UInt8] {
        let width = 320, height = 320
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return bytes
    }
    static func main() async throws {
        let input = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1])))
        let output = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2])))
        for generator in [input, output] { generator.appliesPreferredTrackTransform = true; generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero }
        let target = CMTime(seconds: 0.5, preferredTimescale: 60000)
        let a = try await input.image(at: target), b = try await output.image(at: target)
        let delta = abs(a.actualTime.seconds - b.actualTime.seconds)
        let source = pixels(a.image), rendered = pixels(b.image)
        var changed = 0
        for i in stride(from: 0, to: source.count, by: 4) {
            let diff = (0..<3).map { abs(Int(source[i+$0]) - Int(rendered[i+$0])) }.max()!
            if diff > 60 { changed += 1 }
        }
        let fraction = Double(changed) / (320 * 320)
        print("source=\(a.actualTime.seconds) export=\(b.actualTime.seconds) timestamp_delta_ms=\(delta*1000) changed_fraction=\(fraction)")
        guard delta <= 1.0/30.0, fraction >= 0.002 else { fatalError("Text overlay was not independently detected") }
        if CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "styled-fade" {
            func difference(at seconds: Double) async throws -> Double {
                let time = CMTime(seconds: seconds, preferredTimescale: 60000)
                let original = try await input.image(at: time), edited = try await output.image(at: time)
                guard abs(original.actualTime.seconds - edited.actualTime.seconds) <= 1.0/30 else { fatalError("Misaligned fade frames") }
                let a = pixels(original.image), b = pixels(edited.image)
                var sum = 0
                for i in stride(from: 0, to: a.count, by: 4) { for c in 0..<3 { sum += abs(Int(a[i+c]) - Int(b[i+c])) } }
                return Double(sum) / Double(320*320*3)
            }
            let early = try await difference(at: 0.1), settled = try await difference(at: 1.0)
            print("fade early_MAE=\(early) settled_MAE=\(settled)")
            guard settled >= early * 1.2, settled - early >= 0.4 else { fatalError("Fade was not independently detected") }
            let reference = try await input.image(at: CMTime(seconds: 1, preferredTimescale: 60000))
            let edited = try await output.image(at: CMTime(seconds: 1, preferredTimescale: 60000))
            let original = pixels(reference.image), result = pixels(edited.image)
            var newYellow = 0
            for i in stride(from: 0, to: original.count, by: 4) {
                let yellow = result[i] > 150 && result[i+1] > 150 && result[i+2] < 100
                let wasYellow = original[i] > 150 && original[i+1] > 150 && original[i+2] < 100
                if yellow && !wasYellow { newYellow += 1 }
            }
            let yellowFraction = Double(newYellow) / Double(320*320)
            print("new_yellow_fraction=\(yellowFraction)")
            guard yellowFraction >= 0.001 else { fatalError("Styled text color was not independently detected") }
        }
        print("PASS detected exported visual change; exact text, screen parity and boundaries unverified")
    }
}
