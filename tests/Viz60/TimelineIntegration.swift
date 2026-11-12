import Foundation
import AVFoundation
import CoreMedia
@main
struct TimelineIntegration {
    static func main() async throws {
        let input = URL(fileURLWithPath: CommandLine.arguments[1])
        let sound = URL(fileURLWithPath: CommandLine.arguments[2])
        let output = URL(fileURLWithPath: CommandLine.arguments[3])
        let second = CMTime(seconds: 1, preferredTimescale: 600)
        let clips = [TimelineClip(url: input, sourceRange: CMTimeRange(start: second, duration: second)),
                     TimelineClip(url: input, sourceRange: CMTimeRange(start: .zero, duration: second))]
        let layer = TimelineAudio(url: sound, sourceRange: CMTimeRange(start: .zero, duration: second), timelineStart: CMTime(seconds: 0.5, preferredTimescale: 600))
        let built = try await TimelineEngine.build(clips: clips, audio: [layer])
        guard CMTimeCompare(built.duration, CMTime(seconds: 2, preferredTimescale: 600)) == 0 else { fatalError("timeline duration") }
        try? FileManager.default.removeItem(at: output)
        let session = AVAssetExportSession(asset: built.asset, presetName: AVAssetExportPresetHighestQuality)!
        try await session.export(to: output, as: .mp4)
        let exported = AVURLAsset(url: output)
        let duration = try await exported.load(.duration)
        let video = try await exported.loadTracks(withMediaType: .video)
        let audio = try await exported.loadTracks(withMediaType: .audio)
        guard abs(duration.seconds - 2) < 0.04, video.count == 1, audio.count >= 1 else { fatalError("export tracks/duration") }
        let gen = AVAssetImageGenerator(asset: exported)
        let a = try await gen.image(at: CMTime(seconds: 0.25, preferredTimescale: 600))
        let b = try await gen.image(at: CMTime(seconds: 1.25, preferredTimescale: 600))
        print("PASS duration=\(duration.seconds) video=\(video.count) audio=\(audio.count) decoded=\(a.actualTime.seconds),\(b.actualTime.seconds)")
    }
}
