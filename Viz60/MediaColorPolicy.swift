import Foundation
import AVFoundation
import CoreMedia

/// The current SDR compositor has no validated HDR or wide-gamut color path.
/// Refuse tagged media rather than silently treating it as SDR.
enum MediaColorPolicy {
    enum PolicyError: LocalizedError {
        case unsupportedColor
        var errorDescription: String? {
            "HDR and wide-gamut video are not supported yet. Choose an SDR video."
        }
    }
    static func isUnsupported(transfer: String?, primaries: String?) -> Bool {
        let hdr = [kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String,
                   kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String]
        let wide = [kCMFormatDescriptionColorPrimaries_ITU_R_2020 as String,
                    kCMFormatDescriptionColorPrimaries_P3_D65 as String]
        return transfer.map { hdr.contains($0) } == true || primaries.map { wide.contains($0) } == true
    }
    static func validate(_ track: AVAssetTrack) async throws {
        for description in try await track.load(.formatDescriptions) {
            guard let raw = CMFormatDescriptionGetExtensions(description) else { continue }
            let extensions = raw as NSDictionary
            let transfer = extensions[kCMFormatDescriptionExtension_TransferFunction as String] as? String
            let primaries = extensions[kCMFormatDescriptionExtension_ColorPrimaries as String] as? String
            if isUnsupported(transfer: transfer, primaries: primaries) { throw PolicyError.unsupportedColor }
        }
    }
}
