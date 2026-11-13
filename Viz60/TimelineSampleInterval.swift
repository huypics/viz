import AVFoundation
import CoreMedia
import Foundation

/// Finds the next decoded presentation boundary after a candidate frame.
/// Reading from the candidate time avoids scanning the whole asset and lets
/// AVFoundation perform any necessary decode-order reordering first.
enum TimelineSampleInterval {
    private static let reader = Reader()
    static func contains(url: URL, candidate: CMTime, target: CMTime, sourceEnd: CMTime) async throws -> Bool {
        guard candidate.isNumeric, target.isNumeric, sourceEnd.isNumeric,
              CMTimeCompare(candidate, target) <= 0, CMTimeCompare(target, sourceEnd) < 0 else { return false }
        let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { return false }
        return try await reader.contains(asset: asset, track: track, candidate: candidate, target: target, sourceEnd: sourceEnd)
    }

    /// Serializing these short reads bounds decoder concurrency during a burst
    /// of superseding requests; cancelled requests exit before opening a reader.
    private actor Reader {
        func contains(asset: AVAsset, track: AVAssetTrack, candidate: CMTime, target: CMTime, sourceEnd: CMTime) throws -> Bool {
            try Task.checkCancellation()
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ])
            guard reader.canAdd(output) else { return false }
            output.alwaysCopiesSampleData = false
            reader.add(output)
            reader.timeRange = CMTimeRange(start: candidate, end: sourceEnd)
            guard reader.startReading() else { throw reader.error ?? CancellationError() }
            defer { reader.cancelReading() }
            guard let first = output.copyNextSampleBuffer() else { return false }
            let firstTime = CMSampleBufferGetPresentationTimeStamp(first)
            guard firstTime.isNumeric, CMTimeCompare(firstTime, candidate) == 0 else { return false }
            while let sample = output.copyNextSampleBuffer() {
                try Task.checkCancellation()
                let next = CMSampleBufferGetPresentationTimeStamp(sample)
                guard next.isNumeric else { continue }
                if CMTimeCompare(next, firstTime) > 0 {
                    return CMTimeCompare(target, next) < 0
                }
            }
            guard reader.status == .completed else { return false }
            return CMTimeCompare(target, sourceEnd) < 0
        }
    }
}
