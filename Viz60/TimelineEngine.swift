import Foundation
import AVFoundation
import CoreMedia

/// Times are rational; sources must remain owned and accessible throughout the build/export.
struct TimelineClip {
    let url: URL
    let sourceRange: CMTimeRange
}
struct TimelineAudio {
    let url: URL
    let sourceRange: CMTimeRange
    let timelineStart: CMTime
}
struct TimelineResult {
    let asset: AVMutableComposition
    let duration: CMTime
}
enum TimelineError: LocalizedError {
    case empty, invalidRange, missingVideo, missingAudio, incompatibleGeometry
    var errorDescription: String? {
        switch self {
        case .empty: return "Add at least one video."
        case .invalidRange: return "A clip range is outside its source."
        case .missingVideo: return "A clip has no video track."
        case .missingAudio: return "The audio file has no audio track."
        case .incompatibleGeometry: return "These clips have different orientations or sizes; composition is not yet supported."
        }
    }
}
struct TimelineEngine {
    static func build(clips: [TimelineClip], audio: [TimelineAudio]) async throws -> TimelineResult {
        guard !clips.isEmpty else { throw TimelineError.empty }
        let result = AVMutableComposition()
        guard let video = result.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw TimelineError.missingVideo }
        var cursor = CMTime.zero
        var expectedSize: CGSize?
        var expectedTransform: CGAffineTransform?
        for clip in clips {
            try Task.checkCancellation()
            let asset = AVURLAsset(url: clip.url)
            let duration = try await asset.load(.duration)
            guard clip.sourceRange.isValid, CMTimeCompare(clip.sourceRange.start, .zero) >= 0,
                  CMTimeCompare(clip.sourceRange.duration, .zero) > 0,
                  CMTimeCompare(clip.sourceRange.end, duration) <= 0 else { throw TimelineError.invalidRange }
            guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw TimelineError.missingVideo }
            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            if let expectedSize, let expectedTransform {
                guard size == expectedSize, transform == expectedTransform else { throw TimelineError.incompatibleGeometry }
            } else { expectedSize = size; expectedTransform = transform; video.preferredTransform = transform }
            try video.insertTimeRange(clip.sourceRange, of: track, at: cursor)
            if let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first,
               let track = result.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try track.insertTimeRange(clip.sourceRange, of: sourceAudio, at: cursor)
            }
            cursor = CMTimeAdd(cursor, clip.sourceRange.duration)
        }
        for layer in audio {
            try Task.checkCancellation()
            let asset = AVURLAsset(url: layer.url)
            let duration = try await asset.load(.duration)
            guard layer.sourceRange.isValid, CMTimeCompare(layer.timelineStart, .zero) >= 0,
                  CMTimeCompare(layer.sourceRange.start, .zero) >= 0,
                  CMTimeCompare(layer.sourceRange.duration, .zero) > 0,
                  CMTimeCompare(layer.sourceRange.end, duration) <= 0,
                  CMTimeCompare(CMTimeAdd(layer.timelineStart, layer.sourceRange.duration), cursor) <= 0 else { throw TimelineError.invalidRange }
            guard let source = try await asset.loadTracks(withMediaType: .audio).first,
                  let target = result.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw TimelineError.missingAudio }
            try target.insertTimeRange(layer.sourceRange, of: source, at: layer.timelineStart)
        }
        return TimelineResult(asset: result, duration: cursor)
    }
}
