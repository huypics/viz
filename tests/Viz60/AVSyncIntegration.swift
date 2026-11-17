import Foundation
import AVFoundation
import CoreVideo
import AudioToolbox

/// Synthetic SDR flash + tone bursts. Export through TimelineEngine and decode
/// independently. Tolerance is fixed before measurement: 40 ms (one 30 fps
/// frame plus 6.7 ms for AAC encoding/threshold effects).
@main struct AVSyncIntegration {
 static func main() async throws {
  setbuf(stdout, nil)
  let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  let videoURL = directory.appendingPathComponent("marker-video.mp4")
  let wavURL = directory.appendingPathComponent("marker-audio.wav")
  let sourceURL = directory.appendingPathComponent("marker-source.mp4")
  let outputURL = directory.appendingPathComponent("marker-export.mp4")
  for url in [videoURL,wavURL,sourceURL,outputURL] { try? FileManager.default.removeItem(at: url) }
  let writer = try AVAssetWriter(outputURL: videoURL, fileType: .mp4)
  let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 160, AVVideoHeightKey: 90])
  let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 160, kCVPixelBufferHeightKey as String: 90])
  guard writer.canAdd(input) else { fatalError("Cannot create video writer") }
  writer.add(input); guard writer.startWriting() else { throw writer.error! }; writer.startSession(atSourceTime: .zero)
  for frame in 0..<120 {
   while !input.isReadyForMoreMediaData { try Task.checkCancellation(); await Task.yield() }
   var pixel: CVPixelBuffer?; guard CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pixel) == kCVReturnSuccess, let pixel else { fatalError("No pixel buffer") }
   CVPixelBufferLockBaseAddress(pixel, []); let base = CVPixelBufferGetBaseAddress(pixel)!.assumingMemoryBound(to: UInt8.self)
   let stride = CVPixelBufferGetBytesPerRow(pixel), color: UInt8 = (frame == 30 || frame == 60) ? 255 : 0
   for y in 0..<90 { for x in 0..<160 { let p = base + y * stride + x * 4; p[0] = color; p[1] = color; p[2] = color; p[3] = 255 } }
   CVPixelBufferUnlockBaseAddress(pixel, [])
   guard adaptor.append(pixel, withPresentationTime: CMTime(value: Int64(frame), timescale: 30)) else { throw writer.error! }
  }
  input.markAsFinished(); await writer.finishWriting()
  guard writer.status == .completed else { throw writer.error! }
  let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
  do {
   let file = try AVAudioFile(forWriting: wavURL, settings: format.settings)
   let audio = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 192000)!; audio.frameLength = audio.frameCapacity
   let samples = audio.floatChannelData![0]
   for i in 0..<Int(audio.frameLength) {
    let offset = min(abs(i-48000),abs(i-96000))
    samples[i] = offset < 240 ? Float(0.8 * sin(Double(i) * 2 * .pi * 1000 / 48000)) : 0
   }
   try file.write(from: audio)
  }
  let videoAsset = AVURLAsset(url: videoURL), soundAsset = AVURLAsset(url: wavURL)
  let video = try await videoAsset.loadTracks(withMediaType: .video)[0]
  let sound = try await soundAsset.loadTracks(withMediaType: .audio)[0]
  let source = AVMutableComposition()
  let length = CMTime(seconds: 4, preferredTimescale: 600)
  try source.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: video, at: .zero)
  try source.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: sound, at: .zero)
  guard let sourceExport = AVAssetExportSession(asset: source, presetName: AVAssetExportPresetHighestQuality) else { fatalError("No source exporter") }
  try await sourceExport.export(to: sourceURL, as: .mp4)
  let clips = [TimelineClip(url: sourceURL, sourceRange: CMTimeRange(start: CMTime(seconds: 1.5, preferredTimescale: 600), duration: CMTime(seconds: 1.5, preferredTimescale: 600))), TimelineClip(url: sourceURL, sourceRange: CMTimeRange(start: CMTime(seconds: 0.5, preferredTimescale: 600), duration: CMTime(seconds: 1, preferredTimescale: 600)))]
  let timeline = try await TimelineEngine.build(clips: clips, audio: [])
  guard let exporter = AVAssetExportSession(asset: timeline.asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("No timeline exporter") }
  try await exporter.export(to: outputURL, as: .mp4)
  let result = AVURLAsset(url: outputURL)
  let videoTrack = try await result.loadTracks(withMediaType: .video)[0]
  let audioTracks = try await result.loadTracks(withMediaType: .audio)
  let videoReader = try AVAssetReader(asset: result)
  let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
  videoReader.add(videoOutput); guard videoReader.startReading() else { throw videoReader.error! }
  var flashes: [Double] = []
  while let sample = videoOutput.copyNextSampleBuffer(), let pixel = CMSampleBufferGetImageBuffer(sample) {
   CVPixelBufferLockBaseAddress(pixel, .readOnly); let bytes = CVPixelBufferGetBaseAddress(pixel)!.assumingMemoryBound(to: UInt8.self)
   let value = bytes[(CVPixelBufferGetHeight(pixel)/2)*CVPixelBufferGetBytesPerRow(pixel)+(CVPixelBufferGetWidth(pixel)/2)*4]
   CVPixelBufferUnlockBaseAddress(pixel, .readOnly)
   if value > 180 { flashes.append(CMSampleBufferGetPresentationTimeStamp(sample).seconds) }
  }
  guard videoReader.status == .completed else { throw videoReader.error! }
  var active: [Double] = []
  for audioTrack in audioTracks {
  let audioReader = try AVAssetReader(asset: result)
  let audioOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1])
  audioReader.add(audioOutput); guard audioReader.startReading() else { throw audioReader.error! }
  while let sample = audioOutput.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
   let count = CMBlockBufferGetDataLength(block), start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
   var bytes = [UInt8](repeating: 0, count: count)
   guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("Audio copy failed") }
   for index in stride(from: 0, to: max(0,count-1), by: 2) {
    let value = Int16(bitPattern: UInt16(bytes[index]) | (UInt16(bytes[index+1]) << 8))
    if abs(Int(value)) > 1000 { active.append(start + Double(index/2)/48000) }
   }
  }
  guard audioReader.status == .completed else { throw audioReader.error! }
  }
  print("decoded_audio_tracks=\(audioTracks.count)")
  print("decoded_flashes=\(flashes) audio_active_count=\(active.count) first=\(active.first ?? -1) last=\(active.last ?? -1)")
  for expected in [0.5,2.0] {
   let window = active.filter { abs($0-expected) < 0.1 }
   guard window.count > 100 && window.count < 700,
         let visual = flashes.min(by: { abs($0-expected) < abs($1-expected) }),
         let sound = window.min() else { fatalError("Missing or duplicated A/V marker") }
   let offset = (sound-visual)*1000
   print("expected=\(expected) video=\(visual) audio=\(sound) av_offset_ms=\(offset)")
   guard abs(visual-expected) <= 0.04, abs(offset) <= 40 else { fatalError("A/V tolerance exceeded") }
  }
  guard active.allSatisfy({ abs($0-0.5) < 0.1 || abs($0-2.0) < 0.1 }) else { fatalError("Unexpected decoded audio outside marker windows") }
  guard flashes.count == 2 else { fatalError("Unexpected visual marker count: \(flashes.count)") }
  print("PASS independent decoded A/V markers, trimmed and reordered unfiltered timeline")
 }
}
