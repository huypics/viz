import AVFoundation
import CoreImage
import Foundation

@main struct ColorConsistency {
    static func main() throws {
        guard CommandLine.arguments.count == 4 else { fatalError("Usage: ColorConsistency project.json source.mp4 export.mp4") }
        let project = try JSONDecoder().decode(VideoProject.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
        let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
        let export = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[3]))
        let sourceFrame = try frame(source, at: project.trimStart + 0.5)
        let outputFrame = try frame(export, at: 0.5)
        let expected = FilterEngine.apply(CIImage(cgImage: sourceFrame), project: project)
        let actual = CIImage(cgImage: outputFrame)
        let original = CIImage(cgImage: sourceFrame)
        let lhs = pixels(expected)
        let rhs = pixels(actual)
        let raw = pixels(original)
        var sum = 0.0, baseline = 0.0
        for i in 0..<lhs.count where i % 4 != 3 {
            sum += abs(Double(lhs[i]) - Double(rhs[i]))
            baseline += abs(Double(raw[i]) - Double(rhs[i]))
        }
        let n = Double(lhs.count / 4 * 3)
        print(String(format: "preview_vs_export_mae=%.3f/255 original_vs_export_mae=%.3f/255 source=%dx%d export=%dx%d", sum/n, baseline/n, sourceFrame.width, sourceFrame.height, outputFrame.width, outputFrame.height))
    }
    static func frame(_ asset: AVURLAsset, at seconds: Double) throws -> CGImage {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return try generator.copyCGImage(at: CMTime(seconds: seconds, preferredTimescale: 600), actualTime: nil)
    }
    static func pixels(_ image: CIImage) -> [UInt8] {
        let width = image.extent.width, height = image.extent.height
        let scaled = image.transformed(by: CGAffineTransform(scaleX: 64 / width, y: 64 / height))
        var bytes = [UInt8](repeating: 0, count: 64 * 64 * 4)
        CIContext().render(scaled, toBitmap: &bytes, rowBytes: 64 * 4,
                           bounds: CGRect(x: 0, y: 0, width: 64, height: 64),
                           format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        return bytes
    }
}
