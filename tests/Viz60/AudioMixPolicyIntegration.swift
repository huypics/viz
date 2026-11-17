import AVFoundation
import CoreMedia
import Foundation

/// Checks mix construction and track association; this does not test audible playback.
@main struct AudioMixPolicyIntegration {
    static func main() async throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let silent = dir.appendingPathComponent("marker-video.mp4")
        let sounding = dir.appendingPathComponent("marker-source.mp4")
        let extra = dir.appendingPathComponent("independent-2khz.wav")
        let range = CMTimeRange(start: .zero, duration: CMTime(seconds: 2, preferredTimescale: 600))
        let noAudio = try await TimelineEngine.build(clips: [TimelineClip(url: silent, sourceRange: range)], audio: [])
        guard noAudio.audioMix == nil, try await noAudio.asset.loadTracks(withMediaType: .audio).isEmpty else { fatalError("Unexpected silent mix") }
        let single = try await TimelineEngine.build(clips: [TimelineClip(url: sounding, sourceRange: range)], audio: [])
        guard single.audioMix == nil, try await single.asset.loadTracks(withMediaType: .audio).count == 1 else { fatalError("Unexpected single mix") }
        let layer = TimelineAudio(url: extra, sourceRange: CMTimeRange(start: .zero, duration: CMTime(seconds: 1, preferredTimescale: 600)), timelineStart: CMTime(seconds: 0.5, preferredTimescale: 600))
        let multiple = try await TimelineEngine.build(clips: [TimelineClip(url: sounding, sourceRange: range)], audio: [layer])
        let tracks = try await multiple.asset.loadTracks(withMediaType: .audio)
        guard tracks.count == 2, let mix = multiple.audioMix, mix.inputParameters.count == 2,
              Set(tracks.map(\.trackID)) == Set(mix.inputParameters.map(\.trackID)) else { fatalError("Missing track in mix") }
        print("PASS silent and single-track bypass; two-track mix covers both composition tracks")
    }
}
