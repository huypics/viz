import Foundation
import AVFoundation

/// An explicitly labeled SDR working copy for mixed timelines. The original
/// HDR/wide-color movie remains the stored source and is never replaced.
enum NonSDRVideoPreviewProxy {
    enum Failure: LocalizedError {
        case cannotCreate, cannotExport(String)
        var errorDescription: String? {
            switch self {
            case .cannotCreate: "An SDR preview copy could not be prepared for this mixed-color edit."
            case .cannotExport(let message): "The SDR preview copy could not be prepared: \(message)"
            }
        }
    }

    static func create(source: URL, destination: URL) async throws {
        let asset = AVURLAsset(url: source)
        let presets = await AVAssetExportSession.exportPresets(compatibleWith: asset)
        let preset = presets.contains(AVAssetExportPreset1280x720) ? AVAssetExportPreset1280x720 : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: asset, presetName: preset),
              session.supportedFileTypes.contains(.mp4) else { throw Failure.cannotCreate }
        session.outputURL = destination
        session.outputFileType = .mp4
        session.shouldOptimizeForNetworkUse = false
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            session.exportAsynchronously {
                switch session.status {
                case .completed: continuation.resume()
                case .cancelled: continuation.resume(throwing: CancellationError())
                default: continuation.resume(throwing: Failure.cannotExport(session.error?.localizedDescription ?? "Unknown export error."))
                }
            }
        }
    }
}
