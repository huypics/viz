import Foundation
import AVFoundation
import CoreMedia
@main struct ProjectStoreIntegration {
    static func main() async throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let store = TimelineProjectStore(directory: dir)
        let a = try store.copyMedia(URL(fileURLWithPath: CommandLine.arguments[2]))
        let b = try store.copyMedia(URL(fileURLWithPath: CommandLine.arguments[3]))
        let sound = try store.copyMedia(URL(fileURLWithPath: CommandLine.arguments[4]))
        let second = ProjectTime(CMTime(seconds: 1, preferredTimescale: 600))
        let zero = ProjectTime(.zero)
        let clips = [ProjectClip(id: UUID(), filename: a, start: zero, duration: second), ProjectClip(id: UUID(), filename: b, start: zero, duration: second)]
        let audio = [ProjectAudio(id: UUID(), filename: sound, sourceStart: zero, duration: second, timelineStart: ProjectTime(CMTime(seconds: 0.5, preferredTimescale: 600)))]
        var project = TimelineProject(); project.clips = clips; project.audio = audio
        try store.save(project)
        let reopened = try store.load()
        guard reopened == project, reopened.clips[0].id != reopened.clips[1].id else { fatalError("project restoration") }
        let result = try await store.build(reopened)
        let out = dir.appendingPathComponent("integration.mp4")
        try? FileManager.default.removeItem(at: out)
        let export = AVAssetExportSession(asset: result.asset, presetName: AVAssetExportPresetHighestQuality)!
        try await export.export(to: out, as: .mp4)
        let asset = AVURLAsset(url: out)
        let d = try await asset.load(.duration), v = try await asset.loadTracks(withMediaType: .video), aTracks = try await asset.loadTracks(withMediaType: .audio)
        guard abs(d.seconds - 2) < 0.04, !v.isEmpty, !aTracks.isEmpty else { fatalError("bad export") }
        print("PASS restored=\(reopened.clips.count) independentSources=\(a != b) duration=\(d.seconds) video=\(v.count) audio=\(aTracks.count)")
    }
}
