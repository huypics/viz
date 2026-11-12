import Foundation
import AVFoundation
import CoreMedia

@main struct ColorPolicyIntegration {
 static func main() async throws {
  let hlg = kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String
  let pq = kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String
  let bt2020 = kCMFormatDescriptionColorPrimaries_ITU_R_2020 as String
  let p3 = kCMFormatDescriptionColorPrimaries_P3_D65 as String
  guard MediaColorPolicy.isUnsupported(transfer: hlg, primaries: nil),
        MediaColorPolicy.isUnsupported(transfer: pq, primaries: nil),
        MediaColorPolicy.isUnsupported(transfer: nil, primaries: bt2020),
        MediaColorPolicy.isUnsupported(transfer: nil, primaries: p3),
        !MediaColorPolicy.isUnsupported(transfer: nil, primaries: nil) else { fatalError("Policy mismatch") }
  if CommandLine.arguments.count > 1 {
   let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
   guard let track = try await asset.loadTracks(withMediaType: .video).first else { fatalError("Missing track") }
   do { try await MediaColorPolicy.validate(track); fatalError("Tagged media accepted") }
   catch MediaColorPolicy.PolicyError.unsupportedColor { print("PASS tagged video rejected") }
  }
  print("PASS HDR/wide-gamut tag classification")
 }
}
