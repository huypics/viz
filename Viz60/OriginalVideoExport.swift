import AVFoundation
import Foundation

/// Copy an untouched movie without decoding/encoding. Every rendered edit,
/// resize, speed change, audio mix and FPS conversion uses the normal exporter.
enum OriginalVideoExport {
    static func source(project: TimelineProject, directory: URL) -> URL? {
        guard project.clips.count == 1, project.audio.isEmpty,
              (project.overlays ?? []).allSatisfy({ !($0.visible ?? true) }),
              let clip = project.clips.first, clip.originalImage == nil,
              ["mp4", "mov"].contains(URL(fileURLWithPath: clip.filename).pathExtension.lowercased()),
              clip.playbackRate == 1, clip.start.time == .zero,
              clip.adjustments?.enabled != true, clip.filterName == nil,
              (clip.transitionDuration ?? 0) == 0,
              (clip.framing ?? ClipFraming()) == ClipFraming(),
              (clip.sourceAudioMix ?? AudioClipMix()) == AudioClipMix() else { return nil }
        return directory.appendingPathComponent(clip.filename)
    }

    static func canCopy(source: URL, duration: CMTime, canvas: CGSize, fps: Int) async throws -> Bool {
        let asset = AVURLAsset(url: source)
        let videos = try await asset.loadTracks(withMediaType: .video)
        guard [30, 60].contains(fps), videos.count == 1,
              try await asset.loadTracks(withMediaType: .audio).count <= 1,
              CMTimeCompare(try await asset.load(.duration), duration) == 0,
              let track = videos.first else { return false }
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
        guard abs(bounds.width - canvas.width) < 0.5, abs(bounds.height - canvas.height) < 0.5,
              abs(Double(try await track.load(.nominalFrameRate)) - Double(fps)) < 0.001 else { return false }
        // Metadata's average FPS cannot distinguish CFR from VFR. Validate the
        // actual compressed sample grid; presentation order may differ from
        // decode order for B frames. Bound the scan for very long recordings.
        let range = try await track.load(.timeRange)
        guard range.start == .zero, range.duration.seconds * Double(fps) <= 180_000 else { return false }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return false }
        reader.add(output)
        guard reader.startReading() else { return false }
        defer { reader.cancelReading() }
        var frames = Set<Int64>()
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            // AVAssetReader also emits zero-sample edit-list/timing markers.
            guard CMSampleBufferGetNumSamples(sample) > 0 else { continue }
            let time = CMSampleBufferGetPresentationTimeStamp(sample)
            let frame = time.seconds * Double(fps)
            guard frame.isFinite, frame >= 0, abs(frame - frame.rounded()) < 0.002,
                  frames.insert(Int64(frame.rounded())).inserted else { return false }
        }
        guard reader.status == .completed, !frames.isEmpty,
              frames.min() == 0, frames.max() == Int64(frames.count - 1),
              abs(Double(frames.count) / Double(fps) - range.duration.seconds) <= 1 / Double(fps) else { return false }
        return true
    }
}
