// Compare the decoded export with the source after AVFoundation applies source orientation.
// Filtered RGB MAE tolerance 1...25/255 for this synthetic SDR gradient; not player parity.
import Foundation
import AVFoundation
import CoreGraphics
let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let output = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
let start = Double(CommandLine.arguments[3])!
let done = DispatchSemaphore(value: 0)
func pixels(_ image: CGImage) -> [UInt8] {
 var p = [UInt8](repeating: 0, count: image.width * image.height * 4)
 let context = CGContext(data: &p, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
 context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)); return p
}
Task {
 do {
  let a = AVAssetImageGenerator(asset: source), b = AVAssetImageGenerator(asset: output)
  a.appliesPreferredTrackTransform = true; b.appliesPreferredTrackTransform = true
  a.requestedTimeToleranceBefore = .zero; a.requestedTimeToleranceAfter = .zero
  b.requestedTimeToleranceBefore = .zero; b.requestedTimeToleranceAfter = .zero
  for t in [0.1, 0.4, 0.8] {
   let x = try await a.image(at: CMTime(seconds: start + t, preferredTimescale: 60000))
   let y = try await b.image(at: CMTime(seconds: t, preferredTimescale: 60000))
   guard x.image.width == y.image.width && x.image.height == y.image.height else { fatalError("dimension mismatch") }
   let p = pixels(x.image), q = pixels(y.image)
   var difference = 0; var count = 0
   for i in stride(from: 0, to: p.count, by: 4) { for c in 0..<3 { difference += abs(Int(p[i+c]) - Int(q[i+c])); count += 1 } }
   let mae = Double(difference) / Double(count)
   print("output=\(t) sourceActual=\(x.actualTime.seconds) outputActual=\(y.actualTime.seconds) rgbMAE=\(mae)")
   guard mae > 1 && mae < 25 else { fatalError("unexpected filter or orientation") }
  }
 } catch { print("FAIL \(error)"); exit(1) }
 done.signal()
}
done.wait()
