import AVFoundation
import Foundation
@main struct Inspect {
 static func main() async throws {
  let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
  let tracks = try await asset.loadTracks(withMediaType: .audio)
  print("audio_tracks=\(tracks.count)")
  for track in tracks {
   let range = try await track.load(.timeRange), enabled = try await track.load(.isEnabled)
   print("track=\(track.trackID) enabled=\(enabled) start=\(range.start.seconds) duration=\(range.duration.seconds)")
  }
  if let group = try await asset.loadMediaSelectionGroup(for: .audible) {
   print("audible_options=\(group.options.count) allows_empty=\(group.allowsEmptySelection)")
   let item = AVPlayerItem(asset: asset)
   print("selected=\(String(describing:item.currentMediaSelection.selectedMediaOption(in: group)))")
   for (index, option) in group.options.enumerated() { print("option[\(index)]=\(option.displayName)") }
  } else { print("audible_options=none") }
 }
}
