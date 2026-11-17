import Foundation
import AVFoundation
import CoreGraphics
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let asset = AVURLAsset(url: url)
let sem = DispatchSemaphore(value: 0)
Task {
 do {
  let duration = try await asset.load(.duration)
  let tracks = try await asset.loadTracks(withMediaType: .video)
  guard let track = tracks.first else { fatalError("missing video") }
  let size = try await track.load(.naturalSize)
  let generator = AVAssetImageGenerator(asset: asset)
  generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
  let result = try await generator.image(at: CMTime(seconds: 0.2, preferredTimescale: 600))
  print("duration=\(duration.seconds) dimensions=\(size) decoded=\(result.image.width)x\(result.image.height) actual=\(result.actualTime.seconds)")
  guard abs(duration.seconds - 1) < 0.08 else { fatalError("bad duration") }
 } catch { print("FAIL \(error)"); exit(1) }
 sem.signal()
}
sem.wait()
