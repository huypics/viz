import Foundation
import AVFoundation
import CoreGraphics
let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let sourceB = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
let output = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[3]))
let boundary = CommandLine.arguments.count > 4 ? Double(CommandLine.arguments[4])! : 1.0
let done = DispatchSemaphore(value: 0)
func rgb(_ image: CGImage) -> [UInt8] {
 var p = [UInt8](repeating: 0, count: image.width * image.height * 4)
 let c = CGContext(data: &p, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
 c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)); return p
}
func mae(_ a: [UInt8], _ b: [UInt8]) -> Double {
 var total = 0; var n = 0
 for i in stride(from: 0, to: a.count, by: 4) { for j in 0..<3 { total += abs(Int(a[i+j]) - Int(b[i+j])); n += 1 } }
 return Double(total) / Double(n)
}
Task {
 do {
  let a = AVAssetImageGenerator(asset: source), other = AVAssetImageGenerator(asset: sourceB), b = AVAssetImageGenerator(asset: output)
  for generator in [a,other,b] { generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero }
  for (timeline, generator, wrongGenerator) in [(0.25,a,other),(boundary + 0.25,other,a)] {
   let actual = try await b.image(at: CMTime(seconds: timeline, preferredTimescale: 600))
   let reference = try await generator.image(at: CMTime(seconds: 0.25, preferredTimescale: 600))
   let opposite = try await wrongGenerator.image(at: CMTime(seconds: 0.25, preferredTimescale: 600))
   let observed = rgb(actual.image), correct = mae(observed, rgb(reference.image)), incorrect = mae(observed, rgb(opposite.image))
   print("timeline=\(timeline) output=\(actual.actualTime.seconds) reference=\(reference.actualTime.seconds) correctMAE=\(correct) oppositeMAE=\(incorrect)")
   guard correct < 8, incorrect > correct + 5 else { fatalError("clip ordering mismatch") }
  }
 } catch { print("FAIL \(error)"); exit(1) }
 done.signal()
}
done.wait()
