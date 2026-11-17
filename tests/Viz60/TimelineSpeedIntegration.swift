import AVFoundation
import AudioToolbox
import CoreGraphics
import Foundation

/// Predeclared checks: duration/boundaries within one 30 fps frame plus 2 ms,
/// and RGB MAE <= 15/255 for source-to-export frame mapping.
@main struct TimelineSpeedIntegration {
    static func rms(_ asset: AVAsset, at seconds: Double) async throws -> Double {
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(start: CMTime(seconds: seconds, preferredTimescale: 60000), duration: CMTime(seconds: 0.1, preferredTimescale: 60000))
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
            AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1
        ])
        guard reader.canAdd(output) else { fatalError("Cannot decode audio") }
        reader.add(output); guard reader.startReading() else { fatalError("Cannot start audio reader") }
        var energy = 0.0, count = 0
        while let sample = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
            let length = CMBlockBufferGetDataLength(block)
            var bytes = [UInt8](repeating: 0, count: length)
            guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("Cannot read audio") }
            for i in stride(from: 0, to: length - 1, by: 2) {
                let bits = UInt16(bytes[i]) | UInt16(bytes[i + 1]) << 8
                let value = Double(Int16(bitPattern: bits)) / 32768
                energy += value * value; count += 1
            }
        }
        guard count > 0 else { fatalError("No audio samples") }
        return sqrt(energy / Double(count))
    }
    static func pixels(_ image: CGImage) -> [UInt8] {
        let width = 80, height = 45
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return data
    }
    static func main() async throws {
        let sourceURL = URL(fileURLWithPath: CommandLine.arguments[1])
        let directory = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
        let source = AVURLAsset(url: sourceURL)
        guard !(try await source.loadTracks(withMediaType: .audio)).isEmpty else { fatalError("Fixture has no source audio") }
        let range = CMTimeRange(start: .zero, duration: CMTime(seconds: 3, preferredTimescale: 600))
        for rate in [0.1, 10.0] {
            let built = try await TimelineEngine.build(clips: [TimelineClip(url: sourceURL, sourceRange: range, speed: rate)], audio: [])
            guard abs(built.duration.seconds - 3 / rate) <= 1.0 / 30 + 0.002 else { fatalError("Speed range boundary") }
            print("PASS boundaryRate=\(rate) timeline=\(built.duration.seconds)")
        }
        for rate in [0.0, 10.1, Double.nan] {
            do {
                _ = try await TimelineEngine.build(clips: [TimelineClip(url: sourceURL, sourceRange: range, speed: rate)], audio: [])
                fatalError("Invalid speed accepted")
            } catch TimelineError.invalidRange { print("PASS rejected invalid rate=\(rate)") }
        }
        for rate in [2.0, 0.5] {
            let clips = [TimelineClip(url: sourceURL, sourceRange: range, speed: rate), TimelineClip(url: sourceURL, sourceRange: range)]
            let built = try await TimelineEngine.build(clips: clips, audio: [])
            let firstDuration = 3 / rate, expected = firstDuration + 3
            guard abs(built.duration.seconds - expected) <= 1.0 / 30 + 0.002,
                  abs(built.segments[1].timeRange.start.seconds - firstDuration) <= 1.0 / 30 + 0.002 else { fatalError("Timeline boundary") }
            let audioTracks = try await built.asset.loadTracks(withMediaType: .audio)
            guard audioTracks.count == 2 else { fatalError("Missing source-audio tracks") }
            let firstAudio = try await audioTracks[0].load(.segments).filter { !$0.isEmpty }
            guard let first = firstAudio.first, abs(first.timeMapping.target.duration.seconds - firstDuration) <= 1.0 / 30 + 0.002 else { fatalError("Source audio was not scaled with video") }
            let output = directory.appendingPathComponent("speed-\(rate)-\(UUID().uuidString).mp4")
            guard let session = AVAssetExportSession(asset: built.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("No exporter") }
            session.audioMix = built.audioMix; session.audioTimePitchAlgorithm = .timeDomain
            try await session.export(to: output, as: .mp4)
            let exported = AVURLAsset(url: output)
            let exportedDuration = try await exported.load(.duration).seconds
            guard abs(exportedDuration - expected) <= 1.0 / 30 + 0.002,
                  !(try await exported.loadTracks(withMediaType: .audio)).isEmpty else { fatalError("Export duration/audio") }
            for time in [0.5, firstDuration + 0.5] {
                let level = try await rms(exported, at: time)
                print("rate=\(rate) audioTime=\(time) rms=\(level)")
                guard level > 0.01 else { fatalError("Expected source audio is silent") }
            }
            let src = AVAssetImageGenerator(asset: source), out = AVAssetImageGenerator(asset: exported)
            src.requestedTimeToleranceBefore = .zero; src.requestedTimeToleranceAfter = .zero
            out.requestedTimeToleranceBefore = .zero; out.requestedTimeToleranceAfter = .zero
            for timelineTime in [0.5, firstDuration + 0.5] {
                let sourceTime = timelineTime < firstDuration ? timelineTime * rate : timelineTime - firstDuration
                let a = pixels(try await src.image(at: CMTime(seconds: sourceTime, preferredTimescale: 60000)).image)
                let b = pixels(try await out.image(at: CMTime(seconds: timelineTime, preferredTimescale: 60000)).image)
                var total = 0
                for i in stride(from: 0, to: a.count, by: 4) { for c in 0..<3 { total += abs(Int(a[i+c]) - Int(b[i+c])) } }
                let mae = Double(total) / Double(80 * 45 * 3)
                print("rate=\(rate) timeline=\(timelineTime) source=\(sourceTime) rgbMAE=\(mae)")
                guard mae <= 15 else { fatalError("Source-to-timeline frame mismatch") }
            }
            print("PASS rate=\(rate) duration=\(exportedDuration) boundary=\(firstDuration) scaledSourceAudio=\(first.timeMapping.target.duration.seconds) output=\(output.path)")
        }
    }
}
