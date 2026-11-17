import Foundation
import AVFoundation

// Generate a repeatable 180-second stress fixture from a synthetic >=3-second
// video with audio. It is test media; do not use personal files as inputs.
@main struct GenerateSeekStressFixture {
 static func main() async throws {
  guard CommandLine.arguments.count == 3 else { fatalError("usage: GenerateSeekStressFixture <synthetic-input.mp4> <output.mp4>") }
  let input = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
  guard let video = try await input.loadTracks(withMediaType: .video).first,
        let audio = try await input.loadTracks(withMediaType: .audio).first,
        CMTimeCompare(try await input.load(.duration), CMTime(seconds: 3, preferredTimescale: 600)) >= 0 else { fatalError("Synthetic input must contain >=3 seconds of video and audio") }
  let composition = AVMutableComposition()
  guard let v = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
        let a = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { fatalError("Cannot create tracks") }
  v.preferredTransform = try await video.load(.preferredTransform)
  let duration = CMTime(seconds: 3, preferredTimescale: 600)
  let range = CMTimeRange(start: .zero, duration: duration)
  for index in 0..<60 {
   let start = CMTimeMultiply(duration, multiplier: Int32(index))
   try v.insertTimeRange(range, of: video, at: start)
   try a.insertTimeRange(range, of: audio, at: start)
  }
  let output = URL(fileURLWithPath: CommandLine.arguments[2])
  try? FileManager.default.removeItem(at: output)
  guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else { fatalError("Cannot create exporter") }
  try await exporter.export(to: output, as: .mp4)
  let result = AVURLAsset(url: output)
  let length = try await result.load(.duration)
  guard abs(length.seconds - 180) < 0.1, !(try await result.loadTracks(withMediaType: .audio)).isEmpty else { fatalError("Generated output is incomplete") }
  print("PASS synthetic stress fixture duration=\(length.seconds) audio=yes")
 }
}
