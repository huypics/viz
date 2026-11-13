import AVFoundation
import AudioToolbox
import CoreMedia
import Foundation

@main struct SourceAudioMixIntegration {
    static func amplitude(_ asset: AVAsset, mix: AVAudioMix?, at time: Double, frequency: Double = 2000) async throws -> Double {
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: [AVFormatIDKey:kAudioFormatLinearPCM, AVLinearPCMBitDepthKey:16, AVLinearPCMIsFloatKey:false, AVLinearPCMIsBigEndianKey:false, AVSampleRateKey:48000, AVNumberOfChannelsKey:1])
        output.audioMix = mix
        guard reader.canAdd(output) else { fatalError("Cannot read mix") }
        reader.add(output); guard reader.startReading() else { fatalError("Cannot start reader") }
        var re = 0.0, im = 0.0, count = 0
        while let sample = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
            let start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            let n = CMBlockBufferGetDataLength(block); var bytes = [UInt8](repeating:0,count:n)
            guard CMBlockBufferCopyDataBytes(block, atOffset:0, dataLength:n, destination:&bytes) == kCMBlockBufferNoErr else { fatalError("PCM") }
            for i in stride(from:0,to:max(0,n-1),by:2) {
                let t = start + Double(i/2)/48000
                guard t >= time - 0.01 && t < time + 0.01 else { continue }
                let v = Double(Int16(bitPattern: UInt16(bytes[i]) | (UInt16(bytes[i+1]) << 8))) / 32768
                let p = 2 * Double.pi * frequency * t
                re += v*cos(p); im += v*sin(p); count += 1
            }
        }
        guard reader.status == .completed && count > 500 else { fatalError("Incomplete PCM") }
        return 2 * hypot(re, im) / Double(count)
    }
    static func main() async throws {
        let video = URL(fileURLWithPath: CommandLine.arguments[1])
        let tone = URL(fileURLWithPath: CommandLine.arguments[2])
        let duration = CMTime(seconds: 2.5, preferredTimescale: 600)
        let seedClip = TimelineClip(url: video, sourceRange: CMTimeRange(start: .zero, duration: duration))
        let toneLayer = TimelineAudio(url: tone, sourceRange: CMTimeRange(start: .zero, duration: duration), timelineStart: .zero)
        let seed = try await TimelineEngine.build(clips: [seedClip], audio: [toneLayer])
        let sourceURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("viz-source-audio-\(UUID().uuidString).mp4")
        let outputURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("viz-source-mix-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: sourceURL); try? FileManager.default.removeItem(at: outputURL) }
        guard let seedExport = AVAssetExportSession(asset: seed.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("seed export") }
        seedExport.audioMix = seed.audioMix
        try await seedExport.export(to: sourceURL, as: .mp4)
        let range = CMTimeRange(start: CMTime(seconds: 0.25, preferredTimescale: 600), duration: CMTime(seconds: 2, preferredTimescale: 600))
        var clip = TimelineClip(url: sourceURL, sourceRange: range)
        clip.mix = AudioClipMix(volume: 0.5, muted: false, fadeIn: 0.5, fadeOut: 0.5)
        let timeline = try await TimelineEngine.build(clips: [clip], audio: [])
        guard let mix = timeline.audioMix else { fatalError("source mix missing") }
        guard let output = AVAssetExportSession(asset: timeline.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("source export") }
        output.audioMix = mix; try await output.export(to: outputURL, as: .mp4)
        for (time, expected) in [(0.1, 0.02), (1.0, 0.1), (1.9, 0.02)] {
            let preview = try await amplitude(timeline.asset, mix: mix, at: time)
            let exported = try await amplitude(AVURLAsset(url: outputURL), mix: nil, at: time)
            print("source time=\(time) mix=\(preview) export=\(exported) expected=\(expected)")
            guard abs(preview - expected) < 0.025 && abs(exported - expected) < 0.025 else { fatalError("source envelope") }
        }
        var first = TimelineClip(url: sourceURL, sourceRange: CMTimeRange(start: range.start, duration: CMTime(seconds: 1, preferredTimescale: 600)))
        first.mix = AudioClipMix(volume: 1, muted: true)
        var second = first; second.mix = AudioClipMix(volume: 0.5)
        let sequence = try await TimelineEngine.build(clips: [first, second], audio: [])
        guard let sequenceMix = sequence.audioMix else { fatalError("sequence mix missing") }
        let silent = try await amplitude(sequence.asset, mix: sequenceMix, at: 0.5)
        let audible = try await amplitude(sequence.asset, mix: sequenceMix, at: 1.5)
        print("sequence muted=\(silent) second=\(audible)")
        guard silent < 0.001 && abs(audible - 0.1) < 0.025 else { fatalError("source clip isolation") }
        // A split outside the two fades must preserve the original envelope,
        // including both sides of the cut, in the mix and decoded export.
        var whole = TimelineClip(url: sourceURL, sourceRange: range)
        whole.mix = AudioClipMix(volume: 0.5, fadeIn: 0.4, fadeOut: 0.4)
        let unsplit = try await TimelineEngine.build(clips: [whole], audio: [])
        var left = TimelineClip(url: sourceURL, sourceRange: CMTimeRange(start: range.start, duration: CMTime(seconds: 1, preferredTimescale: 600)))
        left.mix = AudioClipMix(volume: 0.5, fadeIn: 0.4)
        var right = TimelineClip(url: sourceURL, sourceRange: CMTimeRange(start: CMTimeAdd(range.start, left.sourceRange.duration), duration: left.sourceRange.duration))
        right.mix = AudioClipMix(volume: 0.5, fadeOut: 0.4)
        let split = try await TimelineEngine.build(clips: [left, right], audio: [])
        guard let splitExport = AVAssetExportSession(asset: split.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("split export") }
        let splitURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("viz-source-split-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: splitURL) }
        splitExport.audioMix = split.audioMix; try await splitExport.export(to: splitURL, as: .mp4)
        for time in [0.1, 0.6, 0.98, 1.02, 1.4, 1.9] {
            let expected = try await amplitude(unsplit.asset, mix: unsplit.audioMix, at: time)
            let preview = try await amplitude(split.asset, mix: split.audioMix, at: time)
            let exported = try await amplitude(AVURLAsset(url: splitURL), mix: nil, at: time)
            print("split source time=\(time) original=\(expected) mix=\(preview) export=\(exported)")
            guard abs(preview - expected) < 0.012 && abs(exported - expected) < 0.012 else { fatalError("split changed source envelope") }
        }
        print("PASS source audio mix and decoded export; acoustic playback unverified")
    }
}
