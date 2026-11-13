import AVFoundation
import CoreGraphics
import Foundation
import Darwin

/// Synthetic fixture: check saved durations/canvas and sampled boundary frames.
/// Duration tolerance is one 30 fps output frame plus 2 ms; non-black threshold
/// is mean RGB > 5 over the whole output frame, including letterboxing.
@main struct VerifyMixedJourneyExport {
    static func main() async throws {
        setbuf(stdout, nil)
        let metadata = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]
        let clips = metadata["clips"] as! [[String: Any]]
        guard clips.count == 5, (metadata["audio"] as? [[String: Any]])?.count == 1 else { fatalError("Wrong saved clip/audio count") }
        func seconds(_ value: Any?) -> Double {
            let time = value as! [String: NSNumber]
            return time["value"]!.doubleValue / time["timescale"]!.doubleValue
        }
        let durations = clips.map { seconds($0["duration"]) }
        let expected = durations.reduce(0, +)
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
        let duration = try await asset.load(.duration).seconds
        let video = try await asset.loadTracks(withMediaType: .video)[0]
        let size = try await video.load(.naturalSize)
        guard abs(duration - expected) <= 1.0 / 30.0 + 0.002, size == CGSize(width: 180, height: 320) else { fatalError("Duration or canvas mismatch") }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        var cursor = 0.0
        for (index, length) in durations.enumerated() {
            for offset in [0.04, length / 2, length - 0.04] {
                let requested = cursor + offset
                let frame = try await generator.image(at: CMTime(seconds: requested, preferredTimescale: 60000))
                print("frameRequested=\(requested) actual=\(frame.actualTime.seconds)")
                guard abs(frame.actualTime.seconds - requested) <= 1.0 / 30.0 + 0.002 else { fatalError("Frame timestamp mismatch") }
                var data = [UInt8](repeating: 0, count: 64 * 64 * 4)
                let ctx = CGContext(data: &data, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64 * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.draw(frame.image, in: CGRect(x: 0, y: 0, width: 64, height: 64))
                var sum = 0
                for pixel in stride(from: 0, to: data.count, by: 4) { sum += Int(data[pixel]) + Int(data[pixel + 1]) + Int(data[pixel + 2]) }
                let mean = Double(sum) / Double(64 * 64 * 3)
                print("clip=\(index) requested=\(requested) actual=\(frame.actualTime.seconds) meanRGB=\(mean)")
                guard mean > 5 else { fatalError("Unexpected black frame") }
            }
            cursor += length
        }
        print("PASS saved duration/canvas and sampled non-black boundary frames; expected=\(expected) output=\(duration)")
    }
}
