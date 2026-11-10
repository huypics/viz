import AVFoundation
import CoreGraphics

/// Async frame extraction for thumbnails and validation. The caller owns the generator
/// so a cancelled task can stop its outstanding requests.
nonisolated enum VideoFrameGenerator {
    static func image(_ generator: AVAssetImageGenerator, at time: CMTime) async throws -> CGImage {
        try await withCheckedThrowingContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { image, _, error in
                if let image { continuation.resume(returning: image) }
                else { continuation.resume(throwing: error ?? NSError(domain: AVFoundationErrorDomain, code: -1)) }
            }
        }
    }
}
