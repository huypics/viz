import Foundation
import AVFoundation
import CoreMedia

enum MediaColorMode: String, Codable, Hashable, Sendable {
    case sdr, wideColor, hdr
}

/// Read color signaling from the source track. Source files remain untouched;
/// consumers decide whether their playback or render path can preserve it.
enum MediaColorPolicy {
    enum PolicyError: LocalizedError {
        case unsupportedColor
        var errorDescription: String? {
            "This operation needs Viz’s SDR compositor. The HDR or wide-color source is preserved, but this edit can’t be previewed or exported without changing its color range."
        }
    }
    static func isUnsupported(transfer: String?, primaries: String?) -> Bool {
        let hdr = [kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String,
                   kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String]
        let wide = [kCMFormatDescriptionColorPrimaries_ITU_R_2020 as String,
                    kCMFormatDescriptionColorPrimaries_P3_D65 as String]
        return transfer.map { hdr.contains($0) } == true || primaries.map { wide.contains($0) } == true
    }
    static func mode(_ track: AVAssetTrack) async throws -> MediaColorMode {
        var isWideColor = false
        for description in try await track.load(.formatDescriptions) {
            guard let raw = CMFormatDescriptionGetExtensions(description) else { continue }
            let extensions = raw as NSDictionary
            let transfer = extensions[kCMFormatDescriptionExtension_TransferFunction as String] as? String
            let primaries = extensions[kCMFormatDescriptionExtension_ColorPrimaries as String] as? String
            let hdrTransfers = [kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String,
                                kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String]
            if transfer.map({ hdrTransfers.contains($0) }) == true { return .hdr }
            let widePrimaries = [kCMFormatDescriptionColorPrimaries_ITU_R_2020 as String,
                                 kCMFormatDescriptionColorPrimaries_P3_D65 as String]
            isWideColor = isWideColor || (primaries.map { widePrimaries.contains($0) } == true)
        }
        return isWideColor ? .wideColor : .sdr
    }

    static func validate(_ track: AVAssetTrack) async throws {
        if try await mode(track) != .sdr { throw PolicyError.unsupportedColor }
    }
}
