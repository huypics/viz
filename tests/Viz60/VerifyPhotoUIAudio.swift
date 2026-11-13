import Foundation
import AVFoundation
import AudioToolbox

/// Independent PCM check for the synthetic UI fixture: a moved/trimmed tone at
/// [3.0, 5.5) s followed by source audio from the final video after 6.5 s.
@main struct VerifyPhotoUIAudio {
 static func main() async throws {
  let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
  let tracks = try await asset.loadTracks(withMediaType: .audio)
  guard !tracks.isEmpty else { fatalError("No exported audio") }
  var marker: [Double] = [], gap = 0, before = 0
  for track in tracks {
   let reader = try AVAssetReader(asset: asset)
   let output = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM,
     AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
     AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1])
   reader.add(output); guard reader.startReading() else { throw reader.error! }
   while let sample = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
    let count = CMBlockBufferGetDataLength(block), start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
    var bytes = [UInt8](repeating: 0, count: count)
    guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("PCM decode failed") }
    for i in stride(from: 0, to: max(0,count-1), by: 2) {
     let value = Int16(bitPattern: UInt16(bytes[i]) | (UInt16(bytes[i+1]) << 8))
     guard abs(Int(value)) > 1000 else { continue }
     let time = start + Double(i/2)/48000
     if time >= 2.5 && time < 6 { marker.append(time) }
     if time < 2.9 { before += 1 }
     if time >= 5.6 && time < 6.4 { gap += 1 }
    }
   }
   guard reader.status == .completed else { throw reader.error! }
  }
  guard let first = marker.min(), let last = marker.max(), marker.count > 100,
        abs(first - 3) < 0.04, abs(last - 5.5) < 0.04, before == 0, gap == 0 else { fatalError("Audio interval mismatch") }
  print("PASS decoded audio onset=\(first) end=\(last) onsetOffsetMs=\((first-3)*1000) endOffsetMs=\((last-5.5)*1000) tracks=\(tracks.count)")
 }
}
