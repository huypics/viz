import AVFoundation
import CoreMedia
import Foundation
import Darwin

@main struct TimelineFrameRateIntegration {
    static func main() async throws {
        setbuf(stdout, nil)
        let photo = URL(fileURLWithPath: CommandLine.arguments[1])
        let video30 = URL(fileURLWithPath: CommandLine.arguments[2])
        let video24 = URL(fileURLWithPath: CommandLine.arguments[3])
        let video60 = URL(fileURLWithPath: CommandLine.arguments[4])
        let variable = URL(fileURLWithPath: CommandLine.arguments[5])
        func t(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }
        let still = TimelineClip(url: photo, sourceRange: CMTimeRange(start: .zero, duration: t(3.5)), isStill: true)
        func clip(_ url: URL) -> TimelineClip { TimelineClip(url: url, sourceRange: CMTimeRange(start: .zero, duration: t(2))) }
        let first = try await TimelineEngine.build(clips: [still, clip(video30)], audio: [])
        let rate = 1 / first.frameDuration.seconds
        guard abs(rate - 30) < 0.01 else { fatalError("Scaled photo changed project frame rate: \(rate)") }
        let outputTrack = try await first.asset.loadTracks(withMediaType: .video)[0]
        print("scaledTrackRate=\(try await outputTrack.load(.nominalFrameRate)) chosenRate=\(rate)")
        let mixed = try await TimelineEngine.build(clips: [clip(video24), clip(video60)], audio: [])
        guard abs(1 / mixed.frameDuration.seconds - 60) < 0.01 else { fatalError("Mixed video rates") }
        let photoOnly = try await TimelineEngine.build(clips: [still], audio: [])
        guard abs(1 / photoOnly.frameDuration.seconds - 30) < 0.01 else { fatalError("Photo-only fallback") }
        let vfr = try await TimelineEngine.build(clips: [clip(variable)], audio: [])
        print("vfrChosenRate=\(1 / vfr.frameDuration.seconds)")
        guard 1 / vfr.frameDuration.seconds >= 29.99 else { fatalError("VFR cadence is too coarse for source timing") }
        print("PASS scaled photo, mixed video and photo-only frame-rate policy")
    }
}
