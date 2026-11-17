import AVFoundation
import AudioToolbox
import CoreMedia
import Foundation

@main struct AudioEnvelopeIntegration {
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
        let dir = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let video = dir.appendingPathComponent("marker-source.mp4")
        let audio = URL(fileURLWithPath:CommandLine.arguments[2])
        let duration = CMTime(seconds:2.5,preferredTimescale:600)
        let clip = TimelineClip(url:video,sourceRange:CMTimeRange(start:.zero,duration:duration))
        let layer = TimelineAudio(url:audio,sourceRange:CMTimeRange(start:.zero,duration:duration),timelineStart:.zero,mix:AudioClipMix(volume:0.5,muted:false,fadeIn:0.5,fadeOut:0.5))
        let timeline = try await TimelineEngine.build(clips:[clip],audio:[layer])
        guard let mix = timeline.audioMix else { fatalError("Mix missing") }
        for (time, expected) in [(0.1,0.02),(1.0,0.10),(2.4,0.02)] {
            let value = try await amplitude(timeline.asset,mix:mix,at:time)
            print("time=\(time) amplitude=\(value) expected=\(expected)")
            guard abs(value-expected) <= 0.04 else { fatalError("Gain envelope outside tolerance") }
        }
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("viz-r4-envelope-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: url) }
        guard let exporter = AVAssetExportSession(asset: timeline.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("Exporter") }
        exporter.audioMix = mix
        try await exporter.export(to: url, as: .mp4)
        let exported = AVURLAsset(url: url)
        for (time, expected) in [(0.1,0.02),(1.0,0.10),(2.4,0.02)] {
            let value = try await amplitude(exported,mix:nil,at:time)
            print("export time=\(time) amplitude=\(value) expected=\(expected)")
            guard abs(value-expected) <= 0.04 else { fatalError("Export envelope outside tolerance") }
        }
        var muted = layer; muted.mix.muted = true
        let quiet = try await TimelineEngine.build(clips:[clip],audio:[muted])
        guard let mutedMix = quiet.audioMix else { fatalError("Muted mix missing") }
        let value = try await amplitude(quiet.asset,mix:mutedMix,at:1)
        print("muted amplitude=\(value)")
        guard value < 0.001 else { fatalError("Mute failed") }
        let mutedURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("viz-r4-muted-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: mutedURL) }
        guard let mutedExporter = AVAssetExportSession(asset: quiet.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("Muted exporter") }
        mutedExporter.audioMix = mutedMix
        try await mutedExporter.export(to: mutedURL, as: .mp4)
        let mutedOutput = try await amplitude(AVURLAsset(url: mutedURL), mix: nil, at: 1)
        print("muted export amplitude=\(mutedOutput)")
        guard mutedOutput < 0.001 else { fatalError("Exported mute failed") }
        if CommandLine.arguments.count > 3 {
            let secondURL = URL(fileURLWithPath: CommandLine.arguments[3])
            let second = TimelineAudio(url: secondURL, sourceRange: CMTimeRange(start: .zero, duration: CMTime(seconds: 2, preferredTimescale: 600)), timelineStart: CMTime(seconds: 0.5, preferredTimescale: 600), mix: AudioClipMix(volume: 0.25, muted: false, fadeIn: 0.5, fadeOut: 0.5))
            let overlap = try await TimelineEngine.build(clips: [clip], audio: [layer, second])
            guard let overlapMix = overlap.audioMix else { fatalError("Overlap mix missing") }
            // The source fixture contains a 0.8-amplitude 1 kHz impulse for
            // roughly 10 ms centered at 1 s. A 20 ms correlation window should
            // therefore measure about 0.4; use a predeclared 0.30...0.50 band
            // to accommodate AAC and its boundary. The other assertions below
            // independently check both simultaneously mixed audio clips.
            let sourceMarker = try await amplitude(overlap.asset, mix: overlapMix, at: 1.0, frequency: 1000)
            print("overlap source-video 1k amplitude=\(sourceMarker) expected 0.30...0.50")
            guard (0.30...0.50).contains(sourceMarker) else { fatalError("Source-video marker missing from three-source mix") }
            for (time, frequency, expected) in [(0.1,3000.0,0.0),(0.6,3000.0,0.01),(1.0,3000.0,0.05),(1.0,2000.0,0.10)] {
                let measured = try await amplitude(overlap.asset, mix: overlapMix, at: time, frequency: frequency)
                print("overlap time=\(time) frequency=\(frequency) amplitude=\(measured) expected=\(expected)")
                guard abs(measured - expected) <= 0.02 else { fatalError("Overlapping gain or onset outside tolerance") }
            }
            let overlapURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("viz-r4-overlap-\(UUID().uuidString).mp4")
            defer { try? FileManager.default.removeItem(at: overlapURL) }
            guard let overlapExporter = AVAssetExportSession(asset: overlap.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("Overlap exporter") }
            overlapExporter.audioMix = overlapMix
            try await overlapExporter.export(to: overlapURL, as: .mp4)
            let overlapExport = AVURLAsset(url: overlapURL)
            let exportedSourceMarker = try await amplitude(overlapExport, mix: nil, at: 1.0, frequency: 1000)
            print("overlap export source-video 1k amplitude=\(exportedSourceMarker) expected 0.30...0.50")
            guard (0.30...0.50).contains(exportedSourceMarker) else { fatalError("Source-video marker missing from three-source export") }
            for (time, frequency, expected) in [(0.1,3000.0,0.0),(0.6,3000.0,0.01),(1.0,3000.0,0.05),(1.0,2000.0,0.10)] {
                let measured = try await amplitude(overlapExport, mix: nil, at: time, frequency: frequency)
                print("overlap export time=\(time) frequency=\(frequency) amplitude=\(measured) expected=\(expected)")
                guard abs(measured - expected) <= 0.02 else { fatalError("Exported overlap gain or onset outside tolerance") }
            }
        }
        print("PASS mixed PCM and decoded export gain/fades/mute; audible playback unverified")
    }
}
