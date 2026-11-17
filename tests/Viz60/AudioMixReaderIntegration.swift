import AVFoundation
import AudioToolbox
import CoreMedia
import Foundation

/// Reads the timeline through its production audio mix. This is not AVPlayer or audible output.
@main struct AudioMixReaderIntegration {
    static func main() async throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let source = dir.appendingPathComponent("marker-source.mp4")
        let independent = dir.appendingPathComponent("independent-2khz.wav")
        let clips = [TimelineClip(url: source, sourceRange: CMTimeRange(start: CMTime(seconds: 1.5, preferredTimescale: 600), duration: CMTime(seconds: 1.5, preferredTimescale: 600))),
                     TimelineClip(url: source, sourceRange: CMTimeRange(start: CMTime(seconds: 0.5, preferredTimescale: 600), duration: CMTime(seconds: 1, preferredTimescale: 600)))]
        let extra = TimelineAudio(url: independent, sourceRange: CMTimeRange(start: .zero, duration: CMTime(seconds: 2.5, preferredTimescale: 600)), timelineStart: .zero)
        let timeline = try await TimelineEngine.build(clips: clips, audio: [extra])
        let tracks = try await timeline.asset.loadTracks(withMediaType: .audio)
        guard let mix = timeline.audioMix, tracks.count == 3 else { fatalError("Expected all mix inputs") }
        let reader = try AVAssetReader(asset: timeline.asset)
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1])
        output.audioMix = mix
        guard reader.canAdd(output) else { fatalError("Cannot read mix") }
        reader.add(output); guard reader.startReading() else { throw reader.error! }
        var re1 = 0.0, im1 = 0.0, re2 = 0.0, im2 = 0.0, count = 0, total = 0, clipped = 0, onset = Double.infinity
        while let sample = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
            let start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            let n = CMBlockBufferGetDataLength(block); var bytes = [UInt8](repeating: 0, count: n)
            guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: n, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("PCM read") }
            for i in stride(from: 0, to: max(0, n-1), by: 2) {
                let time = start + Double(i/2)/48000
                let value = Double(Int16(bitPattern: UInt16(bytes[i]) | (UInt16(bytes[i+1]) << 8))) / 32768
                total += 1; if abs(value) >= 0.999 { clipped += 1 }
                guard time >= 0.485 && time < 0.515 else { continue }
                if abs(value) > 0.03 { onset = min(onset, time) }
                let p1 = 2 * Double.pi * 1000 * time, p2 = 2 * Double.pi * 2000 * time
                re1 += value * cos(p1); im1 += value * sin(p1); re2 += value * cos(p2); im2 += value * sin(p2); count += 1
            }
        }
        guard reader.status == .completed && count > 0 && clipped == 0 else { fatalError("Mix reader failed or clipped fixture") }
        let a1 = 2 * hypot(re1,im1) / Double(count), a2 = 2 * hypot(re2,im2) / Double(count)
        print("1k=\(a1) 2k=\(a2) onset_minus_flash_ms=\((onset - 0.5) * 1000) clipped=\(clipped)/\(total)")
        guard a1 > 0.02 && a2 > 0.02 && onset.isFinite && abs(onset - 0.5) <= 1.0/30.0 else { fatalError("Missing or mistimed marker") }
        print("PASS production mix reader contains both markers; AVPlayer playback not tested")
    }
}
