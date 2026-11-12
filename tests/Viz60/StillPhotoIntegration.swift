import Foundation
import AVFoundation
import CoreGraphics
import ImageIO

/// Two videos surrounding a trimmed still; output is independently decoded.
@main struct StillPhotoIntegration {
 static func pixels(_ image: CGImage) -> [(Int, Int, Int)] {
  let w = image.width, h = image.height
  var bytes = [UInt8](repeating: 0, count: w*h*4)
  let ctx = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
  return [(w/4,h/4),(3*w/4,h/4),(w/4,3*h/4),(3*w/4,3*h/4)].map { x,y in
   let i = (y*w+x)*4; return (Int(bytes[i]),Int(bytes[i+1]),Int(bytes[i+2]))
  }
 }
 static func main() async throws {
  setbuf(stdout, nil)
  let video = URL(fileURLWithPath: CommandLine.arguments[1]), imageURL = URL(fileURLWithPath: CommandLine.arguments[2])
  let directory = URL(fileURLWithPath: CommandLine.arguments[3], isDirectory: true)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  let proxy = directory.appendingPathComponent("photo.mp4"), output = directory.appendingPathComponent("export.mp4")
  try? FileManager.default.removeItem(at: proxy); try? FileManager.default.removeItem(at: output)
  try await StillPhotoProxy.create(image: imageURL, destination: proxy)
  let duration = try await AVURLAsset(url: proxy).load(.duration)
  guard abs(duration.seconds-3) < 0.04 else { fatalError("Wrong proxy duration") }
  func time(_ s: Double) -> CMTime { CMTime(seconds: s, preferredTimescale: 600) }
  let projectDir = directory.appendingPathComponent("project", isDirectory: true)
  try? FileManager.default.removeItem(at: projectDir)
  let store = TimelineProjectStore(directory: projectDir)
  let ownedVideo = try store.copyMedia(video), ownedProxy = try store.copyMedia(proxy), ownedImage = try store.copyMedia(imageURL)
  var project = TimelineProject()
  project.clips = [ProjectClip(id: UUID(), filename: ownedVideo, start: ProjectTime(.zero), duration: ProjectTime(time(0.5))),
                   ProjectClip(id: UUID(), filename: ownedProxy, start: ProjectTime(time(0.5)), duration: ProjectTime(time(2.5)), originalImage: ownedImage),
                   ProjectClip(id: UUID(), filename: ownedVideo, start: ProjectTime(time(1)), duration: ProjectTime(time(0.5)))]
  let ownedAudio = try store.copyMedia(URL(fileURLWithPath: CommandLine.arguments[4]))
  project.audio = [ProjectAudio(id: UUID(), filename: ownedAudio, sourceStart: ProjectTime(.zero), duration: ProjectTime(time(1)), timelineStart: ProjectTime(time(0.75)))]
  try store.save(project)
  let reopened = try store.load()
  guard reopened == project, reopened.clips[1].originalImage == ownedImage else { fatalError("Photo project restoration failed") }
  let timeline = try await store.build(reopened)
  guard !timeline.requiresCanvasComposition, abs(timeline.duration.seconds-3.5) < 0.001 else { fatalError("Unexpected composition") }
  let session = AVAssetExportSession(asset: timeline.asset, presetName: AVAssetExportPresetHighestQuality)!
  try await session.export(to: output, as: .mp4)
  let exported = AVURLAsset(url: output), length = try await exported.load(.duration)
  guard abs(length.seconds-3.5) <= 1.0/30 else { fatalError("Unexpected export duration") }
  let audioTrack = try await exported.loadTracks(withMediaType: .audio)[0]
  let reader = try AVAssetReader(asset: exported)
  let audio = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1])
  reader.add(audio); guard reader.startReading() else { throw reader.error! }
  var active: [Double] = []
  while let sample = audio.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
   let count = CMBlockBufferGetDataLength(block), start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
   var bytes = [UInt8](repeating: 0, count: count)
   guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("PCM decode failed") }
   for index in stride(from: 0, to: max(0, count-1), by: 2) {
    let value = Int16(bitPattern: UInt16(bytes[index]) | (UInt16(bytes[index+1]) << 8))
    if abs(Int(value)) > 1000 { active.append(start + Double(index/2)/48000) }
   }
  }
  guard reader.status == .completed, let onset = active.first, let end = active.last,
        abs(onset - 0.75) < 0.04, abs(end - 1.75) < 0.04 else { fatalError("Independent audio timing mismatch") }
  print("photo audio onset=\(onset) end=\(end)")
  let imageSource = CGImageSourceCreateWithURL(imageURL as CFURL, nil)!
  let reference = pixels(CGImageSourceCreateImageAtIndex(imageSource, 0, nil)!)
  let generator = AVAssetImageGenerator(asset: exported); generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
  for requested in [0.5, 0.7, 1.5, 2.9, 2.96] {
   let frame = try await generator.image(at: time(requested)), values = pixels(frame.image)
   let errors = zip(reference,values).flatMap { a,b in [abs(a.0-b.0),abs(a.1-b.1),abs(a.2-b.2)] }
   print("requested=\(requested) actual=\(frame.actualTime.seconds) maxCornerError=\(errors.max()!) reference=\(reference) output=\(values)")
   guard errors.max()! <= 25 else { fatalError("Photo color or orientation mismatch") }
  }
  var extendedProject = reopened
  extendedProject.clips[1].duration = ProjectTime(time(5))
  try store.save(extendedProject)
  let extended = try await store.build(store.load())
  let extendedURL = directory.appendingPathComponent("extended.mp4")
  try? FileManager.default.removeItem(at: extendedURL)
  let extendedSession = AVAssetExportSession(asset: extended.asset, presetName: AVAssetExportPresetHighestQuality)!
  try await extendedSession.export(to: extendedURL, as: .mp4)
  let extendedAsset = AVURLAsset(url: extendedURL), extendedDuration = try await extendedAsset.load(.duration)
  guard abs(extendedDuration.seconds - 6) <= 1.0/30 else { fatalError("Extended photo duration mismatch") }
  let extendedGenerator = AVAssetImageGenerator(asset: extendedAsset)
  extendedGenerator.requestedTimeToleranceBefore = .zero; extendedGenerator.requestedTimeToleranceAfter = .zero
  for requested in [0.5, 3.2, 5.4] {
   let frame = try await extendedGenerator.image(at: time(requested)), values = pixels(frame.image)
   let errors = zip(reference,values).flatMap { a,b in [abs(a.0-b.0),abs(a.1-b.1),abs(a.2-b.2)] }
   print("extended requested=\(requested) actual=\(frame.actualTime.seconds) maxCornerError=\(errors.max()!)")
   guard errors.max()! <= 25 else { fatalError("Extended photo mismatch") }
  }
  print("PASS trimmed still between two video clips; duration=\(length.seconds)")
 }
}
