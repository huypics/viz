import Foundation
import AVFoundation
import CoreVideo
import QuartzCore

/// Host diagnostic only: records whether an unconditional pull immediately
/// after a seek returns a stale frame and whether hasNewPixelBuffer was true.
/// It does not measure the app's compositor or onscreen presentation.
@main struct VideoOutputSeekDiagnostic {
 @MainActor static func main() async throws {
  let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
  let item = AVPlayerItem(asset: asset)
  let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
  item.add(output)
  let player = AVPlayer(playerItem: item); player.pause()
  var completed = 0, failed = 0, nilCount = 0, staleNew = 0, staleNotNew = 0, accepted = 0
  var differences: [Double] = []
  for i in 0..<200 {
   let target = CMTime(seconds: i.isMultiple(of: 2) ? 3.1 : 4.0, preferredTimescale: 60000)
   let ok = await player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
   if ok { completed += 1 } else { failed += 1 }
   let fresh = output.hasNewPixelBuffer(forItemTime: target)
   var presented = CMTime.invalid
   let frame = output.copyPixelBuffer(forItemTime: target, itemTimeForDisplay: &presented)
   guard frame != nil, presented.isNumeric else { nilCount += 1; continue }
   let diff = abs(presented.seconds - target.seconds); differences.append(diff)
   if diff > 1.0/30.0 + 0.002 { if fresh { staleNew += 1 } else { staleNotNew += 1 } }
   else { accepted += 1 }
  }
  print("attempts=200 completed=\(completed) failed=\(failed) nil=\(nilCount) inTolerance=\(accepted) staleHasNew=\(staleNew) staleNotNew=\(staleNotNew) maxDifferenceSeconds=\(differences.max() ?? -1)")
 }
}
