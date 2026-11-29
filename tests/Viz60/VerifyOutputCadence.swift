import AVFoundation
import Foundation

/// Independently inspect the completed movie, rather than trusting the selected
/// settings or the encoder's nominal frame-rate metadata.
@main struct VerifyOutputCadence {
    static func main() async throws {
        guard CommandLine.arguments.count == 6,
              let width = Double(CommandLine.arguments[2]), let height = Double(CommandLine.arguments[3]),
              let fps = Double(CommandLine.arguments[4]), let expectedDuration = Double(CommandLine.arguments[5]) else {
            fatalError("Expected movie, width, height, FPS and duration")
        }
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let track = try await asset.loadTracks(withMediaType: .video)[0]
        let size = try await track.load(.naturalSize)
        let nominal = try await track.load(.nominalFrameRate)
        let duration = try await asset.load(.duration).seconds
        guard size.width == width, size.height == height, abs(Double(nominal) - fps) < 0.01,
              abs(duration - expectedDuration) <= 1 / fps else { fatalError("Output settings mismatch: \(size), \(nominal) fps, \(duration)s") }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        guard reader.startReading() else { throw reader.error! }
        var times: [Double] = []
        while let sample = output.copyNextSampleBuffer() {
            if CMSampleBufferGetNumSamples(sample) > 0 { times.append(CMSampleBufferGetPresentationTimeStamp(sample).seconds) }
        }
        guard reader.status == .completed, times.count > 1 else { fatalError("Unreadable video samples") }
        times.sort()
        for index in 1..<times.count {
            guard abs(times[index] - times[index - 1] - 1 / fps) < 0.0001 else { fatalError("Variable/missing output frame at \(index)") }
        }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 400, height: 400)
        for seconds in [0.5, duration / 2, duration - 0.05] {
            let frame = try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 60000))
            guard frame.image.width > 0 else { fatalError("Undecodable output frame") }
        }
        print("PASS \(Int(width))x\(Int(height)) \(nominal)fps \(duration)s frames=\(times.count); every frame interval verified; beginning/middle/end decoded")
    }
}
