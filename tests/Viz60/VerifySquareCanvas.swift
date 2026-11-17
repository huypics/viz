import Foundation
import AVFoundation
import CoreGraphics

// Synthetic 180x320 portrait followed by 320x180 landscape on a 320x320
// canvas. Expected fitted extents are 180x320 and 320x180, centered. Three
// pixels of boundary tolerance allow threshold and H.264 compression effects.
let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let done = DispatchSemaphore(value: 0)
Task {
 do {
  let duration = try await asset.load(.duration)
  guard abs(duration.seconds - 6) < 0.08 else { fatalError("Unexpected duration") }
  let generator = AVAssetImageGenerator(asset: asset)
  generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
  for time in [1.0, 4.0] {
   let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
   let image = frame.image, width = image.width, height = image.height
   guard width == 320, height == 320, abs(frame.actualTime.seconds - time) < 1.0 / 25 else { fatalError("Geometry or timestamp") }
   var pixels = [UInt8](repeating: 0, count: width * height * 4)
   let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
   context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
   var rows: [Int] = [], columns: [Int] = []
   for y in 0..<height {
    var count = 0
    for x in 0..<width { let i = (y * width + x) * 4; if Int(pixels[i]) + Int(pixels[i+1]) + Int(pixels[i+2]) > 45 { count += 1 } }
    if count > width / 5 { rows.append(y) }
   }
   for x in 0..<width {
    var count = 0
    for y in 0..<height { let i = (y * width + x) * 4; if Int(pixels[i]) + Int(pixels[i+1]) + Int(pixels[i+2]) > 45 { count += 1 } }
    if count > height / 5 { columns.append(x) }
   }
   print("request=\(time) actual=\(frame.actualTime.seconds) rows=\(rows.count) columns=\(columns.count)")
   if time < 3 {
    guard rows.count >= 300, abs(columns.count - 180) <= 4 else { fatalError("Portrait fit bounds") }
   } else {
    guard columns.count >= 300, abs(rows.count - 180) <= 4 else { fatalError("Landscape fit bounds") }
   }
  }
  print("PASS square canvas decoded fit bounds")
 } catch { print("FAIL \(error)"); exit(1) }
 done.signal()
}
done.wait()
