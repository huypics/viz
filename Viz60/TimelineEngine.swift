import Foundation
import AVFoundation
import CoreMedia

struct TimelineClip { let url: URL; let sourceRange: CMTimeRange; var isStill = false; var mix = AudioClipMix(); var speed: Double = 1; var colorMode: MediaColorMode? = nil; var transitionDuration: Double = 0 }
struct AudioClipMix: Codable, Equatable {
    var volume: Float = 1
    var muted = false
    var fadeIn: Double = 0
    var fadeOut: Double = 0
}
struct TimelineAudio { let url: URL; let sourceRange: CMTimeRange; let timelineStart: CMTime; var mix = AudioClipMix() }
struct TimelineVideoSegment {
    let trackID: CMPersistentTrackID
    let timeRange: CMTimeRange
    let transform: CGAffineTransform
    let transitionDuration: Double
}
struct TimelineResult {
    let asset: AVMutableComposition
    /// One immutable mix, including clip envelopes, is shared by player and exporter.
    let audioMix: AVAudioMix?
    let duration: CMTime
    let segments: [TimelineVideoSegment]
    let canvas: CGSize
    let requiresCanvasComposition: Bool
    let sourceColorModes: [MediaColorMode]
    /// Chosen from original video sources, before still-image time scaling.
    let frameDuration: CMTime
}
enum TimelineError: LocalizedError {
    case empty, invalidRange, missingVideo, missingAudio, incompatibleGeometry, overlayOutOfBounds, unsupportedColorProcessing, exportSettingsMismatch
    var errorDescription: String? {
        switch self {
        case .empty: return "Add at least one video."
        case .invalidRange: return "A clip range is outside its source."
        case .missingVideo: return "A clip has no video track."
        case .missingAudio: return "The audio file has no audio track."
        case .incompatibleGeometry: return "The video has invalid geometry."
        case .overlayOutOfBounds: return "Move or shorten overlays before shortening the timeline."
        case .unsupportedColorProcessing: return "This HDR or wide-color clip is imported and preserved. Viz’s current custom compositor uses 8-bit SDR buffers, so canvas changes, filters, framing, and overlays are unavailable for this project."
        case .exportSettingsMismatch: return "The encoder could not produce the selected resolution and frame rate. Please try another export setting."
        }
    }
}
struct TimelineEngine {
    private static func audioParameters(track: AVCompositionTrack, settings: AudioClipMix,
                                        start: CMTime, duration: CMTime) throws -> AVAudioMixInputParameters {
        guard settings.volume.isFinite, (0...1).contains(settings.volume), settings.fadeIn.isFinite, settings.fadeOut.isFinite,
              settings.fadeIn >= 0, settings.fadeOut >= 0 else { throw TimelineError.invalidRange }
        let parameters = AVMutableAudioMixInputParameters(track: track)
        let volume: Float = settings.muted ? 0 : settings.volume
        let half = duration.seconds / 2
        let fadeIn = CMTime(seconds: min(settings.fadeIn, half), preferredTimescale: 60000)
        let fadeOut = CMTime(seconds: min(settings.fadeOut, half), preferredTimescale: 60000)
        if CMTimeCompare(fadeIn, .zero) > 0 {
            parameters.setVolumeRamp(fromStartVolume: 0, toEndVolume: volume, timeRange: CMTimeRange(start: start, duration: fadeIn))
        } else { parameters.setVolume(volume, at: start) }
        if CMTimeCompare(fadeOut, .zero) > 0 {
            parameters.setVolumeRamp(fromStartVolume: volume, toEndVolume: 0,
                                     timeRange: CMTimeRange(start: CMTimeSubtract(CMTimeAdd(start, duration), fadeOut), duration: fadeOut))
        }
        return parameters
    }
    private struct PreparedClip {
        let clip: TimelineClip
        // The source must outlive track insertion into the composition.
        let asset: AVURLAsset
        let track: AVAssetTrack
        let size: CGSize
        let transform: CGAffineTransform
        let bounds: CGRect
        let minimumFrameDuration: CMTime
        let nominalFrameRate: Float
        let colorMode: MediaColorMode
        let videoRange: CMTimeRange
    }

    /// Some camera files have an audio tail beyond the last video sample.
    /// Repeat that final sample over the tail so custom compositors receive a
    /// source frame throughout the existing project duration.
    private static func finalSampleRange(asset: AVAsset, track: AVAssetTrack, videoRange: CMTimeRange) throws -> CMTimeRange {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        guard reader.canAdd(output) else { throw TimelineError.missingVideo }
        output.alwaysCopiesSampleData = false
        reader.add(output)
        let lookback = CMTimeMaximum(videoRange.start, CMTimeSubtract(videoRange.end, CMTime(seconds: 2, preferredTimescale: 60000)))
        reader.timeRange = CMTimeRange(start: lookback, end: videoRange.end)
        guard reader.startReading() else { throw reader.error ?? TimelineError.missingVideo }
        defer { reader.cancelReading() }
        var last: CMTime?
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            let time = CMSampleBufferGetPresentationTimeStamp(sample)
            if time.isNumeric, CMTimeCompare(time, videoRange.end) < 0,
               last.map({ CMTimeCompare(time, $0) > 0 }) ?? true { last = time }
        }
        guard reader.status == .completed, let last,
              CMTimeCompare(last, videoRange.end) < 0 else { throw reader.error ?? TimelineError.missingVideo }
        return CMTimeRange(start: last, end: videoRange.end)
    }

    static func build(clips: [TimelineClip], audio: [TimelineAudio], canvas requestedCanvas: CGSize? = nil) async throws -> TimelineResult {
        guard !clips.isEmpty else { throw TimelineError.empty }
        var prepared: [PreparedClip] = []
        for clip in clips {
            try Task.checkCancellation()
            guard clip.speed.isFinite, (0.1...10).contains(clip.speed), !clip.isStill || clip.speed == 1 else { throw TimelineError.invalidRange }
            let asset = AVURLAsset(url: clip.url)
            let duration = try await asset.load(.duration)
            guard clip.sourceRange.isValid, CMTimeCompare(clip.sourceRange.start, .zero) >= 0,
                  CMTimeCompare(clip.sourceRange.duration, .zero) > 0,
                  (clip.isStill || CMTimeCompare(clip.sourceRange.end, duration) <= 0) else { throw TimelineError.invalidRange }
            guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw TimelineError.missingVideo }
            let colorMode = try await MediaColorPolicy.mode(track)
            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let rate = (try? await track.load(.nominalFrameRate)) ?? 0
            let minimumFrameDuration = (try? await track.load(.minFrameDuration)) ?? .invalid
            let videoRange = try await track.load(.timeRange)
            let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
            guard bounds.width.isFinite, bounds.height.isFinite, bounds.width > 0, bounds.height > 0,
                  abs(transform.a * transform.d - transform.b * transform.c) > 0.000001 else { throw TimelineError.incompatibleGeometry }
            prepared.append(PreparedClip(clip: clip, asset: asset, track: track, size: size, transform: transform, bounds: bounds,
                                         minimumFrameDuration: minimumFrameDuration, nominalFrameRate: rate,
                                         colorMode: clip.colorMode ?? colorMode, videoRange: videoRange))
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
        var mixParameters: [AVAudioMixInputParameters] = []
        var segments: [TimelineVideoSegment] = []
        for entry in prepared {
            try Task.checkCancellation()
            guard let video = shared ?? result.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw TimelineError.missingVideo }
            if shared == nil && CMTimeCompare(cursor, .zero) > 0 {
                video.insertEmptyTimeRange(CMTimeRange(start: .zero, duration: cursor))
            }
            let timelineDuration = CMTimeMultiplyByFloat64(entry.clip.sourceRange.duration, multiplier: 1 / entry.clip.speed)
            guard timelineDuration.isNumeric, CMTimeCompare(timelineDuration, .zero) > 0 else { throw TimelineError.invalidRange }
            if entry.clip.isStill {
                let sourceDuration = try await entry.asset.load(.duration)
                let range = CMTimeRange(start: .zero, duration: sourceDuration)
                try video.insertTimeRange(range, of: entry.track, at: cursor)
                video.scaleTimeRange(CMTimeRange(start: cursor, duration: sourceDuration), toDuration: entry.clip.sourceRange.duration)
            } else {
                if CMTimeCompare(entry.clip.sourceRange.end, entry.videoRange.end) > 0 {
                    let coveredDuration = CMTimeMaximum(.zero, CMTimeSubtract(entry.videoRange.end, entry.clip.sourceRange.start))
                    if CMTimeCompare(coveredDuration, .zero) > 0 {
                        try video.insertTimeRange(CMTimeRange(start: entry.clip.sourceRange.start, duration: coveredDuration), of: entry.track, at: cursor)
                    }
                    let tail = CMTimeSubtract(entry.clip.sourceRange.duration, coveredDuration)
                    let final = try finalSampleRange(asset: entry.asset, track: entry.track, videoRange: entry.videoRange)
                    let tailStart = CMTimeAdd(cursor, coveredDuration)
                    try video.insertTimeRange(final, of: entry.track, at: tailStart)
                    video.scaleTimeRange(CMTimeRange(start: tailStart, duration: final.duration), toDuration: tail)
                } else {
                    try video.insertTimeRange(entry.clip.sourceRange, of: entry.track, at: cursor)
                }
                if entry.clip.speed != 1 {
                    video.scaleTimeRange(CMTimeRange(start: cursor, duration: entry.clip.sourceRange.duration), toDuration: timelineDuration)
                }
            }
            segments.append(TimelineVideoSegment(trackID: video.trackID, timeRange: CMTimeRange(start: cursor, duration: timelineDuration), transform: entry.transform, transitionDuration: entry.clip.transitionDuration))
            if let sourceAudio = try await entry.asset.loadTracks(withMediaType: .audio).first {
                guard let target = result.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw TimelineError.missingAudio }
                try target.insertTimeRange(entry.clip.sourceRange, of: sourceAudio, at: cursor)
                if entry.clip.speed != 1 {
                    target.scaleTimeRange(CMTimeRange(start: cursor, duration: entry.clip.sourceRange.duration), toDuration: timelineDuration)
                }
                mixParameters.append(try audioParameters(track: target, settings: entry.clip.mix,
                                                         start: cursor, duration: timelineDuration))
            }
            cursor = CMTimeAdd(cursor, timelineDuration)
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
            mixParameters.append(try audioParameters(track: target, settings: layer.mix,
                                                     start: layer.timelineStart, duration: layer.sourceRange.duration))
        }
        let audioMix: AVAudioMix?
        if mixParameters.count > 1 || audio.contains(where: { $0.mix != AudioClipMix() }) || clips.contains(where: { $0.mix != AudioClipMix() }) {
            let mix = AVMutableAudioMix()
            mix.inputParameters = mixParameters
            audioMix = mix
        } else { audioMix = nil }
        let videos = prepared.filter { !$0.clip.isStill }
        let minimums = videos.map { CMTimeMultiplyByFloat64($0.minimumFrameDuration, multiplier: 1 / $0.clip.speed) }.filter { $0.isNumeric && CMTimeCompare($0, .zero) > 0 }
        let nominalRates = videos.map { $0.nominalFrameRate * Float($0.clip.speed) }.filter { $0.isFinite && $0 > 0 }
        let nominalDuration = nominalRates.max().map { CMTime(seconds: 1 / Double($0), preferredTimescale: 60000) }
        let shortestSourceFrame = minimums.min(by: { CMTimeCompare($0, $1) < 0 })
        var frameDuration: CMTime
        if let shortestSourceFrame, let nominalDuration, CMTimeCompare(nominalDuration, .zero) > 0 {
            frameDuration = CMTimeMinimum(shortestSourceFrame, nominalDuration)
        } else if let shortestSourceFrame { frameDuration = shortestSourceFrame }
        else if let nominalDuration, CMTimeCompare(nominalDuration, .zero) > 0 { frameDuration = nominalDuration }
        else { frameDuration = CMTime(value: 1, timescale: 30) }
        // A VFR average can be much slower than an individual frame. Keep a
        // 30 fps minimum grid for those sources so their changes are not
        // quantized to the slow average. One 1/60000 s tick accounts for
        // nominal-rate conversion rounding when identifying a variable source.
        let tick = CMTime(value: 1, timescale: 60000)
        let variable = videos.contains { entry in
            guard entry.nominalFrameRate.isFinite, entry.nominalFrameRate > 0,
                  entry.minimumFrameDuration.isNumeric,
                  CMTimeCompare(entry.minimumFrameDuration, .zero) > 0 else { return false }
            let average = CMTime(seconds: 1 / Double(entry.nominalFrameRate), preferredTimescale: 60000)
            return CMTimeCompare(CMTimeSubtract(average, entry.minimumFrameDuration), tick) > 0
        }
        if variable { frameDuration = CMTimeMinimum(frameDuration, CMTime(value: 1, timescale: 30)) }
        return TimelineResult(asset: result, audioMix: audioMix, duration: cursor, segments: segments, canvas: canvas,
                              requiresCanvasComposition: needsCanvas, sourceColorModes: prepared.map(\.colorMode),
                              frameDuration: frameDuration)
    }
}
