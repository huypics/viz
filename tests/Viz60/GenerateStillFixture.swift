import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Locally generated asymmetric SDR image; no user media is needed.
@main struct GenerateStillFixture {
 static func main() throws {
  guard CommandLine.arguments.count == 2 else { fatalError("Expected output path") }
  let width = 160, height = 90
  let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                          bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let colors: [CGColor] = [CGColor(red: 1, green: 0, blue: 0, alpha: 1), CGColor(red: 0, green: 1, blue: 0, alpha: 1),
                           CGColor(red: 0, green: 0, blue: 1, alpha: 1), CGColor(red: 1, green: 1, blue: 0, alpha: 1)]
  for i in 0..<4 {
   context.setFillColor(colors[i]); context.fill(CGRect(x: (i%2)*80, y: (i/2)*45, width: 80, height: 45))
  }
  let url = URL(fileURLWithPath: CommandLine.arguments[1])
  guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil), let image = context.makeImage() else { fatalError("Cannot create PNG") }
  CGImageDestinationAddImage(destination, image, nil)
  guard CGImageDestinationFinalize(destination) else { fatalError("Cannot write PNG") }
  print("PASS synthetic PNG generated")
 }
}
