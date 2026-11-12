import Foundation
import AVFoundation
import CoreGraphics
import ImageIO
import Darwin

setbuf(stdout, nil)

// Synthetic SDR comparison. Before examining results: exact size, timestamps
// within one 30-fps frame plus 2 ms, RGB MAE <= 12/255 and p95 <= 35/255.
let docs = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let exportDir = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let semaphore = DispatchSemaphore(value: 0)
func pixels(_ image: CGImage) -> [UInt8] {
 var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
 let context = CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
 context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)); return data
}
Task {
 do {
  let root = try JSONSerialization.jsonObject(with: Data(contentsOf: docs.appendingPathComponent("player-parity.json"))) as! [String: Any]
  let name = root["export"] as! String, rows = root["samples"] as! [[String: Any]]
  let asset = AVURLAsset(url: exportDir.appendingPathComponent(name))
  let generator = AVAssetImageGenerator(asset: asset)
  generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
  var checked = 0
  for row in rows {
   guard let presented = row["presented"] as? Double, let file = row["file"] as? String,
         let source = CGImageSourceCreateWithURL(docs.appendingPathComponent(file) as CFURL, nil),
         let preview = CGImageSourceCreateImageAtIndex(source, 0, nil) else { print("MISSING \(row)"); continue }
   let frame = try await generator.image(at: CMTime(seconds: presented, preferredTimescale: 60000))
   guard preview.width == frame.image.width, preview.height == frame.image.height else { fatalError("Dimension mismatch") }
   let a = pixels(preview), b = pixels(frame.image)
   var sum = 0, diffs = [Int](); diffs.reserveCapacity(preview.width * preview.height * 3)
   for i in stride(from: 0, to: a.count, by: 4) { for c in 0..<3 { let d = abs(Int(a[i+c]) - Int(b[i+c])); sum += d; diffs.append(d) } }
   diffs.sort(); let mae = Double(sum) / Double(diffs.count), p95 = diffs[Int(Double(diffs.count-1) * 0.95)]
   let requestDeltaMs = (presented - (row["requested"] as! Double)) * 1000
   let deltaMs = (frame.actualTime.seconds - presented) * 1000
   print("requested=\(row["requested"]!) player=\(presented) export=\(frame.actualTime.seconds) requestDeltaMs=\(requestDeltaMs) exportDeltaMs=\(deltaMs) RGB_MAE=\(mae) p95=\(p95)")
   guard abs(requestDeltaMs) <= (1000.0 / 30.0 + 2), abs(deltaMs) <= (1000.0 / 30.0 + 2), mae <= 12, p95 <= 35 else { fatalError("Parity tolerance exceeded") }
   checked += 1
  }
  guard checked == rows.count && checked == 5 else { fatalError("Player frame capture incomplete") }
  print("PASS AVPlayer output versus decoded export; displayed pixels not tested")
 } catch { print("FAIL \(error)"); exit(1) }
 semaphore.signal()
}
semaphore.wait()
