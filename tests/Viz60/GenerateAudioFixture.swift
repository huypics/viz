import Foundation
import AVFoundation
let video = AVURLAsset(url: URL(fileURLWithPath: "/tmp/viz60-fixture.mp4"))
let audio = AVURLAsset(url: URL(fileURLWithPath: "/tmp/viz60-tone.wav"))
let composition = AVMutableComposition()
let done = DispatchSemaphore(value: 0)
Task {
 do {
  let v = try await video.loadTracks(withMediaType: .video)[0]
  let a = try await audio.loadTracks(withMediaType: .audio)[0]
  let range = CMTimeRange(start: .zero, duration: CMTime(seconds: 3, preferredTimescale: 600))
  try composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(range, of: v, at: .zero)
  try composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(range, of: a, at: .zero)
  let dest = URL(fileURLWithPath: "/tmp/viz60-fixture-audio.mp4"); try? FileManager.default.removeItem(at: dest)
  let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)!
  try await session.export(to: dest, as: .mp4)
  print("synthetic audio fixture created")
 } catch { print("FAIL \(error)") }
 done.signal()
}
done.wait()
