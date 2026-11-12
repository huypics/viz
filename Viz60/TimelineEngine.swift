import Foundation
import AVFoundation
import CoreMedia

struct TimelineClip { let url: URL; let sourceRange: CMTimeRange; var isStill = false }
struct TimelineAudio { let url: URL; let sourceRange: CMTimeRange; let timelineStart: CMTime }
struct TimelineVideoSegment {
    let trackID: CMPersistentTrackID
    let timeRange: CMTimeRange
    let transform: CGAffineTransform
}
struct TimelineResult {
    let asset: AVMutableComposition
    let duration: CMTime
    let segments: [TimelineVideoSegment]
    let canvas: CGSize
    let requiresCanvasComposition: Bool
}
enum TimelineError: LocalizedError {
    case empty, invalidRange, missingVideo, missingAudio, incompatibleGeometry
    var errorDescription: String? {
        switch self {
        case .empty: return "Add at least one video."
        case .invalidRange: return "A clip range is outside its source."
        case .missingVideo: return "A clip has no video track."
        case .missingAudio: return "The audio file has no audio track."
        case .incompatibleGeometry: return "The video has invalid geometry."
        }
    }
}
struct TimelineEngine {
    private struct PreparedClip {
        let clip: TimelineClip
        // The source must outlive track insertion into the composition.
        let asset: AVURLAsset
        let track: AVAssetTrack
        let size: CGSize
        let transform: CGAffineTransform
        let bounds: CGRect
    }
    static func build(clips: [TimelineClip], audio: [TimelineAudio], canvas requestedCanvas: CGSize? = nil) async throws -> TimelineResult {
        guard !clips.isEmpty else { throw TimelineError.empty }
        var prepared: [PreparedClip] = []
        for clip in clips {
            try Task.checkCancellation()
            let asset = AVURLAsset(url: clip.url)
            let duration = try await asset.load(.duration)
            guard clip.sourceRange.isValid, CMTimeCompare(clip.sourceRange.start, .zero) >= 0,
                  CMTimeCompare(clip.sourceRange.duration, .zero) > 0,
                  (clip.isStill || CMTimeCompare(clip.sourceRange.end, duration) <= 0) else { throw TimelineError.invalidRange }
            guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw TimelineError.missingVideo }
            try await MediaColorPolicy.validate(track)
            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
            guard bounds.width.isFinite, bounds.height.isFinite, bounds.width > 0, bounds.height > 0,
                  abs(transform.a * transform.d - transform.b * transform.c) > 0.000001 else { throw TimelineError.incompatibleGeometry }
            prepared.append(PreparedClip(clip: clip, asset: asset, track: track, size: size, transform: transform, bounds: bounds))
        }
        let first = prepared[0]
        let canvas = requestedCanvas ?? CGSize(width: first.bounds.width.rounded(), height: first.bounds.height.rounded())
        guard canvas.width.isFinite, canvas.height.isFinite, canvas.width > 0, canvas.height > 0 else { throw TimelineError.incompatibleGeometry }
        let mixed = prepared.contains { $0.size != first.size || $0.transform != first.transform }
        let firstSize = CGSize(width: first.bounds.width.rounded(), height: first.bounds.height.rounded())
        let needsCanvas = mixed || canvas != firstSize
        let result = AVMutableComposition()
        let shared = needsCanvas ? nil : result.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        if !needsCanvas && shared == nil { throw TimelineError.missingVideo }
        shared?.preferredTransform = first.transform
        var cursor = CMTime.zero
        var segments: [TimelineVideoSegment] = []
        for entry in prepared {
            try Task.checkCancellation()
            guard let video = shared ?? result.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw TimelineError.missingVideo }
            if shared == nil && CMTimeCompare(cursor, .zero) > 0 {
                video.insertEmptyTimeRange(CMTimeRange(start: .zero, duration: cursor))
            }
            if entry.clip.isStill {
                let sourceDuration = try await entry.asset.load(.duration)
                let range = CMTimeRange(start: .zero, duration: sourceDuration)
                try video.insertTimeRange(range, of: entry.track, at: cursor)
                video.scaleTimeRange(CMTimeRange(start: cursor, duration: sourceDuration), toDuration: entry.clip.sourceRange.duration)
            } else {
                try video.insertTimeRange(entry.clip.sourceRange, of: entry.track, at: cursor)
            }
            segments.append(TimelineVideoSegment(trackID: video.trackID, timeRange: CMTimeRange(start: cursor, duration: entry.clip.sourceRange.duration), transform: entry.transform))
            if let sourceAudio = try await entry.asset.loadTracks(withMediaType: .audio).first,
               let target = result.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try target.insertTimeRange(entry.clip.sourceRange, of: sourceAudio, at: cursor)
            }
            cursor = CMTimeAdd(cursor, entry.clip.sourceRange.duration)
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
        return TimelineResult(asset: result, duration: cursor, segments: segments, canvas: canvas, requiresCanvasComposition: needsCanvas)
    }
}
