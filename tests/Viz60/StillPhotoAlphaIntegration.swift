import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Darwin

/// Tests the currently supported opaque-black canvas, not preservation of alpha.
@main struct StillPhotoAlphaIntegration {
    static func main() async throws {
        setbuf(stdout, nil)
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let png = directory.appendingPathComponent("alpha.png")
        let output = directory.appendingPathComponent("proxy.mp4")
        try? FileManager.default.removeItem(at: output)
        let context = CGContext(data: nil, width: 320, height: 180, bitsPerComponent: 8,
                                bytesPerRow: 320 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.clear(CGRect(x: 0, y: 0, width: 320, height: 180))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 0.5))
        context.fill(CGRect(x: 160, y: 0, width: 160, height: 180))
        let destination = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        guard CGImageDestinationFinalize(destination) else { fatalError("PNG creation failed") }
        let source = CGImageSourceCreateWithURL(png as CFURL, nil)!
        let sourceImage = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        var reference = [UInt8](repeating: 0, count: 320 * 180 * 4)
        let referenceContext = CGContext(data: &reference, width: 320, height: 180, bitsPerComponent: 8,
                                         bytesPerRow: 320 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        referenceContext.setFillColor(CGColor(gray: 0, alpha: 1))
        referenceContext.fill(CGRect(x: 0, y: 0, width: 320, height: 180))
        referenceContext.draw(sourceImage, in: CGRect(x: 0, y: 0, width: 320, height: 180))
        try await StillPhotoProxy.create(image: png, destination: output)
        let frame = try await AVAssetImageGenerator(asset: AVURLAsset(url: output)).image(at: CMTime(seconds: 1, preferredTimescale: 600)).image
        var pixels = [UInt8](repeating: 0, count: 320 * 180 * 4)
        let decoded = CGContext(data: &pixels, width: 320, height: 180, bitsPerComponent: 8,
                                bytesPerRow: 320 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        decoded.draw(frame, in: CGRect(x: 0, y: 0, width: 320, height: 180))
        func rgb(_ x: Int) -> [Int] { let i = (90 * 320 + x) * 4; return (0..<3).map { Int(pixels[i + $0]) } }
        let transparent = rgb(80), translucent = rgb(240)
        let i = (90 * 320 + 240) * 4
        let expected = (0..<3).map { Int(reference[i + $0]) }
        print("transparent=\(transparent) translucentRed=\(translucent) reference=\(expected)")
        guard transparent.allSatisfy({ $0 <= 6 }), zip(translucent, expected).allSatisfy({ abs($0 - $1) <= 8 }) else {
            fatalError("Incorrect alpha over black")
        }
        print("PASS transparent and half-alpha pixels over black")
    }
}
