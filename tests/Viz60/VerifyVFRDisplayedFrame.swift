import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

@main struct VerifyVFRDisplayedFrame {
    static func main() async throws {
        let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let generator = AVAssetImageGenerator(asset: source)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        let frame = try await generator.image(at: CMTime(seconds: 1.072, preferredTimescale: 60000))
        guard abs(frame.actualTime.seconds - 0.5) < 0.001 else { fatalError("Unexpected reference timestamp") }
        let screenshot = CGImageSourceCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[2]) as CFURL, nil)!
        let screen = CGImageSourceCreateImageAtIndex(screenshot, 0, nil)!
        // The UI reported a 280-point square at (61, 159.67), at 3x scale.
        // Exclude the lower quarter containing the play control.
        let crop = screen.cropping(to: CGRect(x: 183, y: 479, width: 840, height: 630))!
        let reference = frame.image.cropping(to: CGRect(x: 0, y: 0, width: 64, height: 48))!
        func pixels(_ image: CGImage) -> [UInt8] {
            var data = [UInt8](repeating: 0, count: 64 * 48 * 4)
            let context = CGContext(data: &data, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 64 * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 48)); return data
        }
        let displayed = pixels(crop), expected = pixels(reference)
        var total = 0, histogram = [Int](repeating: 0, count: 256)
        for index in stride(from: 0, to: displayed.count, by: 4) { for channel in 0..<3 {
            let error = abs(Int(displayed[index + channel]) - Int(expected[index + channel])); total += error; histogram[error] += 1
        }}
        let count = 64 * 48 * 3, mae = Double(total) / Double(count)
        var sum = 0, p95 = 255
        for (value, amount) in histogram.enumerated() { sum += amount; if sum >= count * 95 / 100 { p95 = value; break } }
        print("requested=1.072 sourceFrame=\(frame.actualTime.seconds) mae=\(mae) p95=\(p95)")
        guard mae <= 12 && p95 <= 35 else { fatalError("VFR screen differs from source frame") }
        print("PASS displayed VFR frame versus decoded source")
    }
}
