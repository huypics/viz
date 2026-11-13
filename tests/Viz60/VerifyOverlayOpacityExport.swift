import AVFoundation
import CoreGraphics
import Foundation

@main struct VerifyOverlayOpacityExport {
    static func pixel(_ image: CGImage) -> [Double] {
        let w = 320, h = 320
        var bytes = [UInt8](repeating: 0, count: w*h*4)
        let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x:0,y:0,width:w,height:h))
        let i = (h/2*w+w/2)*4
        return (0..<3).map { Double(bytes[i+$0]) }
    }
    static func main() async throws {
        let input = AVAssetImageGenerator(asset: AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1])))
        let output = AVAssetImageGenerator(asset: AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[2])))
        for generator in [input,output] { generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero }
        let time = CMTime(seconds:0.5,preferredTimescale:60000)
        let a = try await input.image(at:time), b = try await output.image(at:time)
        let source = pixel(a.image), actual = pixel(b.image)
        let expected = [(source[0]+255)/2, source[1]/2, source[2]/2]
        let errors = zip(expected,actual).map { abs($0-$1) }
        print("source_time=\(a.actualTime.seconds) export_time=\(b.actualTime.seconds) source=\(source) expected=\(expected) actual=\(actual) errors=\(errors)")
        guard abs(a.actualTime.seconds-b.actualTime.seconds) <= 1.0/30, errors.allSatisfy({ $0 <= 30 }) else { fatalError("Opacity blend outside tolerance") }
        print("PASS 50% opacity at one sample; broad color-space behavior unverified")
    }
}
