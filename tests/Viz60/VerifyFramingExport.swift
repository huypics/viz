import AVFoundation
import CoreGraphics
import Foundation

// Predeclared fixture check: 180x320, six seconds within one 30 fps frame;
// the first landscape clip fills the top/bottom bands while the second uses
// fit letterboxing. Band means are RGB levels on the decoded 0...255 scale.
@main struct VerifyFramingExport {
    static func main() async throws {
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let duration = try await asset.load(.duration).seconds
        guard abs(duration - 6) <= 1.0 / 30 + 0.002 else { fatalError("Unexpected duration: \(duration)") }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        for (time, fill) in [(1.0, true), (4.0, false)] {
            let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
            let image = frame.image
            guard image.width == 180, image.height == 320, abs(frame.actualTime.seconds - time) <= 1.0 / 30 + 0.002 else { fatalError("Unexpected frame geometry or time") }
            var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
            let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8,
                                    bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            func band(_ rows: Range<Int>) -> Double {
                var total = 0
                for y in rows { for x in 0..<image.width { let i = (y * image.width + x) * 4; total += Int(bytes[i]) + Int(bytes[i+1]) + Int(bytes[i+2]) } }
                return Double(total) / Double(rows.count * image.width * 3)
            }
            let top = band(0..<16), bottom = band(304..<320)
            print("time=\(frame.actualTime.seconds) fill=\(fill) top=\(top) bottom=\(bottom)")
            if fill { guard top > 10, bottom > 10 else { fatalError("Fill left an unexpected black band") } }
            else { guard top < 5, bottom < 5 else { fatalError("Fit lost its letterbox") } }
        }
        if CommandLine.arguments.count == 4 {
            let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
            let sourceGenerator = AVAssetImageGenerator(asset: source)
            sourceGenerator.requestedTimeToleranceBefore = .zero; sourceGenerator.requestedTimeToleranceAfter = .zero
            let sourceFrame = try await sourceGenerator.image(at: CMTime(seconds: 1, preferredTimescale: 60000))
            let outputFrame = try await generator.image(at: CMTime(seconds: 1, preferredTimescale: 60000))
            guard sourceFrame.image.width == 320, sourceFrame.image.height == 180 else { fatalError("Unexpected source geometry") }
            let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3]))
            let project = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            let first = (project["clips"] as! [[String: Any]])[0]
            let framing = first["framing"] as! [String: Any]
            let x = framing["x"] as! Double, zoom = framing["zoom"] as! Double
            guard framing["fill"] as? Bool == true, abs(framing["y"] as! Double) < 0.001 else { fatalError("Unexpected test framing") }
            let scale = max(180.0 / 320.0, 320.0 / 180.0) * zoom
            let sourceX = Int((160.0 - x * 180.0 / scale).rounded())
            func centerRGB(_ image: CGImage, x: Int, y: Int) -> [Double] {
                var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
                let context = CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                return (0..<3).map { Double(pixels[(y * image.width + x) * 4 + $0]) }
            }
            let expected = centerRGB(sourceFrame.image, x: sourceX, y: 90)
            let actual = centerRGB(outputFrame.image, x: 90, y: 160)
            let error = zip(expected, actual).map { abs($0 - $1) }.reduce(0, +) / 3
            print("offset=\(x) zoom=\(zoom) expectedSourceX=\(sourceX) source=\(expected) output=\(actual) rgbMAE=\(error)")
            guard error <= 15 else { fatalError("Framing offset did not map to the expected source pixel") }
        }
        print("PASS decoded fit/fill geometry and duration")
    }
}
