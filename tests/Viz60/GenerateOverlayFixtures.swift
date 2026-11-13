import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func image(red: CGFloat, green: CGFloat, blue: CGFloat) -> CGImage {
    let c = CGContext(data: nil, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 128*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.clear(CGRect(x: 0, y: 0, width: 128, height: 128))
    c.setFillColor(CGColor(red: red, green: green, blue: blue, alpha: 1))
    c.fill(CGRect(x: 16, y: 16, width: 96, height: 96))
    c.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    c.fill(CGRect(x: 20, y: 20, width: 12, height: 12))
    return c.makeImage()!
}
let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let png = directory.appendingPathComponent("viz-r5-overlay-static.png")
let gif = directory.appendingPathComponent("viz-r5-overlay-animation.gif")
guard !FileManager.default.fileExists(atPath: png.path), !FileManager.default.fileExists(atPath: gif.path) else { fatalError("Refusing to overwrite fixture") }
let p = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(p, image(red: 1, green: 0, blue: 0), nil)
guard CGImageDestinationFinalize(p) else { fatalError("PNG") }
let g = CGImageDestinationCreateWithURL(gif as CFURL, UTType.gif.identifier as CFString, 2, nil)!
CGImageDestinationSetProperties(g, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (color, delay) in [((CGFloat(0), CGFloat(1), CGFloat(0)), 0.2), ((CGFloat(0), CGFloat(0), CGFloat(1)), 0.4)] {
    CGImageDestinationAddImage(g, image(red: color.0, green: color.1, blue: color.2), [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay]] as CFDictionary)
}
guard CGImageDestinationFinalize(g) else { fatalError("GIF") }
print("PASS generated transparent PNG and irregular-delay GIF")
