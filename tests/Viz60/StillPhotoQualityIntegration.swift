import Foundation
import AVFoundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Synthetic SDR gradient with fine chroma detail. Thresholds are fixed before
/// evaluation: RGB MAE <= 8 and p95 <= 20 on the complete decoded frame.
@main struct StillPhotoQualityIntegration {
 static func main() async throws {
  setbuf(stdout, nil)
  let side = Int(CommandLine.arguments[1])!, width = side, height = side * 9 / 16
  let directory = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  let png = directory.appendingPathComponent("source.png"), proxy = directory.appendingPathComponent("proxy.mp4")
  try? FileManager.default.removeItem(at: png); try? FileManager.default.removeItem(at: proxy)
  var pixels = [UInt8](repeating: 0, count: width * height * 4)
  for y in 0..<height { for x in 0..<width {
   let i = (y * width + x) * 4
   if y < height / 4 && x < width / 2 {
    let stripe = (x / 4).isMultiple(of: 2)
    pixels[i] = stripe ? 230 : 20; pixels[i+1] = 40; pixels[i+2] = stripe ? 20 : 230
   } else { pixels[i] = UInt8(x * 255 / max(1,width-1)); pixels[i+1] = UInt8(y * 255 / max(1,height-1)); pixels[i+2] = 128 }
   pixels[i+3] = 255
  }}
  let referenceContext = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width*4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let image = referenceContext.makeImage()!
  let destination = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(destination, image, nil); guard CGImageDestinationFinalize(destination) else { fatalError("PNG write") }
  let start = ContinuousClock.now
  try await StillPhotoProxy.create(image: png, destination: proxy)
  let elapsed = start.duration(to: .now)
  let frame = try await AVAssetImageGenerator(asset: AVURLAsset(url: proxy)).image(at: CMTime(seconds: 1.5, preferredTimescale: 600))
  guard frame.image.width == width && frame.image.height == height else { fatalError("Dimensions changed") }
  var decoded = [UInt8](repeating: 0, count: pixels.count)
  let resultContext = CGContext(data: &decoded, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width*4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  resultContext.draw(frame.image, in: CGRect(x: 0, y: 0, width: width, height: height))
  // Compare to an independently decoded PNG in the same color space.
  let source = CGImageSourceCreateWithURL(png as CFURL,nil)!, decodedSource = CGImageSourceCreateImageAtIndex(source,0,nil)!
  var reference = [UInt8](repeating: 0, count: pixels.count)
  let sourceContext = CGContext(data: &reference, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width*4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  sourceContext.draw(decodedSource, in: CGRect(x: 0, y: 0, width: width, height: height))
  var histogram = [Int](repeating: 0, count: 256), sum: Int64 = 0, detailSum: Int64 = 0, detailCount = 0
  for i in stride(from: 0, to: reference.count, by: 4) {
   let pixel = i / 4, x = pixel % width, y = pixel / width
   for c in 0..<3 { let d = abs(Int(reference[i+c])-Int(decoded[i+c])); histogram[d] += 1; sum += Int64(d)
    if y < height/4 && x < width/2 { detailSum += Int64(d); detailCount += 1 }
   }
  }
  let count = width * height * 3, threshold = Int(Double(count) * 0.95)
  var cumulative = 0, p95 = 255
  for (value, amount) in histogram.enumerated() { cumulative += amount; if cumulative >= threshold { p95 = value; break } }
  let mae = Double(sum) / Double(count)
  print("size=\(width)x\(height) actualTime=\(frame.actualTime.seconds) proxyPreparation=\(elapsed) mae=\(mae) p95=\(p95) detailMAE=\(Double(detailSum)/Double(detailCount)) proxyBytes=\((try FileManager.default.attributesOfItem(atPath: proxy.path)[.size] as? NSNumber)?.intValue ?? -1)")
  guard mae <= 8 && p95 <= 20 else { fatalError("Predeclared quality tolerance exceeded") }
  print("PASS full-frame still proxy quality")
 }
}
