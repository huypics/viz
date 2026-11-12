import Foundation
import AVFoundation
import CoreGraphics

// Synthetic portrait A followed by landscape B. The expected fit is calculated
// independently: a 180x320 portrait canvas and a 320x180 source give a centered
// 180x101.25 image. AAC/video compression can extend the black boundary by 3 px.
let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let portraitFirst = CommandLine.arguments.count < 3 || CommandLine.arguments[2] != "landscape-first"
let done = DispatchSemaphore(value: 0)
Task {
 do {
  let duration = try await asset.load(.duration)
  guard abs(duration.seconds - 6) < 0.08 else { fatalError("Unexpected duration") }
  let generator = AVAssetImageGenerator(asset: asset)
  generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
  for time in [1.0, 2.9, 3.1, 4.0, 5.5] {
   let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
   let image = frame.image, width = image.width, height = image.height
   guard width == 180 && height == 320, abs(frame.actualTime.seconds - time) < 1.0 / 25 else { fatalError("Geometry or timestamp") }
   var pixels = [UInt8](repeating: 0, count: width * height * 4)
   let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
   context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
   var rows: [Int] = []
   for y in 0..<height {
    var count = 0
    for x in 0..<width { let i = (y * width + x) * 4; if Int(pixels[i]) + Int(pixels[i+1]) + Int(pixels[i+2]) > 45 { count += 1 } }
    if count > width / 5 { rows.append(y) }
   }
   print("request=\(time) actual=\(frame.actualTime.seconds) size=\(width)x\(height) contentRows=\(rows.first ?? -1)...\(rows.last ?? -1) count=\(rows.count)")
   let isPortrait = (time < 3) == portraitFirst
   if isPortrait { guard rows.count >= 300 else { fatalError("Portrait frame missing") } }
   else {
    guard let first = rows.first, let last = rows.last, abs(Double(rows.count) - 101.25) <= 4,
          abs(Double(first + last) / 2 - 159.5) <= 3 else { fatalError("Landscape fit bounds") }
   }
  }
  let audio = try await asset.loadTracks(withMediaType: .audio)
  guard !audio.isEmpty else { fatalError("Audio missing") }
  print("PASS synthetic mixed canvas geometry and boundary samples")
 } catch { print("FAIL \(error)"); exit(1) }
 done.signal()
}
done.wait()
