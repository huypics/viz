import Foundation
import AVFoundation
import CoreMedia
import CoreGraphics
@main struct VerifyEditedTimeline {
    static func pixels(_ image: CGImage) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)); return bytes
    }
    static func main() async throws {
        let store = TimelineProjectStore(directory: URL(fileURLWithPath: CommandLine.arguments[1]))
        let project = try store.load(), output = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
        let generator = AVAssetImageGenerator(asset: output); generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        var cursor = 0.0
        for (index, clip) in project.clips.enumerated() {
            let relative = min(0.25, clip.duration.time.seconds / 2)
            let reference = AVAssetImageGenerator(asset: AVURLAsset(url: store.directory.appendingPathComponent(clip.filename)))
            reference.requestedTimeToleranceBefore = .zero; reference.requestedTimeToleranceAfter = .zero
            let source = try await reference.image(at: CMTime(seconds: clip.start.time.seconds + relative, preferredTimescale: 60000))
            let actual = try await generator.image(at: CMTime(seconds: cursor + relative, preferredTimescale: 60000))
            let p = pixels(source.image), q = pixels(actual.image)
            guard p.count == q.count else { fatalError("dimensions") }
            var sum = 0, count = 0
            for i in stride(from: 0, to: p.count, by: 4) { for c in 0..<3 { sum += abs(Int(p[i+c]) - Int(q[i+c])); count += 1 } }
            let mae = Double(sum) / Double(count)
            print("clip=\(index) sourceActual=\(source.actualTime.seconds) exportActual=\(actual.actualTime.seconds) RGB_MAE=\(mae)")
            guard mae < 12 else { fatalError("frame mismatch") }
            cursor += clip.duration.time.seconds
        }
        let length = try await output.load(.duration)
        let audio = try await output.loadTracks(withMediaType: .audio)
        print("savedDuration=\(cursor) outputDuration=\(length.seconds) audioTracks=\(audio.count)")
        guard abs(length.seconds - cursor) < 0.08, !audio.isEmpty else { fatalError("duration or audio missing") }
    }
}
