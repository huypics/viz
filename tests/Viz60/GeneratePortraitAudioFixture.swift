import AVFoundation
import Foundation

/// Combines synthetic test media; never pass personal media or overwrite output.
@main struct GeneratePortraitAudioFixture {
    static func main() async throws {
        let video = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let audio = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
        let destination = URL(fileURLWithPath: CommandLine.arguments[3])
        guard !FileManager.default.fileExists(atPath: destination.path) else { fatalError("Output exists") }
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
              let sourceVideo = try await video.loadTracks(withMediaType: .video).first,
              let sourceAudio = try await audio.loadTracks(withMediaType: .audio).first else { fatalError("Missing fixture track") }
        let duration = CMTimeMinimum(try await video.load(.duration), try await audio.load(.duration))
        let range = CMTimeRange(start: .zero, duration: duration)
        try videoTrack.insertTimeRange(range, of: sourceVideo, at: .zero)
        try audioTrack.insertTimeRange(range, of: sourceAudio, at: .zero)
        videoTrack.preferredTransform = try await sourceVideo.load(.preferredTransform)
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else { fatalError("No exporter") }
        try await session.export(to: destination, as: .mp4)
        print("PASS generated synthetic portrait/audio fixture, duration=\(duration.seconds)")
    }
}
