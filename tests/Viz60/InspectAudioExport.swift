import Foundation
import AVFoundation
import CoreMedia
let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let expected = Double(CommandLine.arguments[2])!
let done = DispatchSemaphore(value: 0)
Task {
 do {
  let duration = try await asset.load(.duration)
  let video = try await asset.loadTracks(withMediaType: .video)
  let audio = try await asset.loadTracks(withMediaType: .audio)
  guard let track = audio.first, video.count == 1, abs(duration.seconds - expected) < 0.08 else { fatalError("missing tracks or wrong duration") }
  let reader = try AVAssetReader(asset: asset)
  let output = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey:kAudioFormatLinearPCM, AVLinearPCMBitDepthKey:16, AVLinearPCMIsFloatKey:false, AVLinearPCMIsBigEndianKey:false])
  reader.add(output); guard reader.startReading() else { fatalError("reader failed") }
  var samples = 0; var nonzero = 0
  while let buffer = output.copyNextSampleBuffer() {
   guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
   let n = CMBlockBufferGetDataLength(block); var bytes = [UInt8](repeating: 0, count: n)
   CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: n, destination: &bytes)
   samples += n / 2
   for i in stride(from: 0, to: n - 1, by: 2) { if bytes[i] != 0 || bytes[i+1] != 0 { nonzero += 1 } }
  }
  print("duration=\(duration.seconds) video=\(video.count) audio=\(audio.count) pcmSamples=\(samples) nonzero=\(nonzero)")
  guard samples > 0 && nonzero > samples / 2 else { fatalError("audio missing or silent") }
 } catch { print("FAIL \(error)"); exit(1) }
 done.signal()
}
done.wait()
