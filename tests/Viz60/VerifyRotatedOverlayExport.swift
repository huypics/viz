import AVFoundation
import CoreGraphics
import Foundation

@main struct VerifyRotatedOverlayExport {
    static func pixel(_ image: CGImage, x: Double, y: Double) -> (Int, Int, Int) {
        let w = 320, h = 320
        var bytes = [UInt8](repeating:0,count:w*h*4)
        let context = CGContext(data:&bytes,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        let i = (Int(y*Double(h))*w+Int(x*Double(w)))*4
        return (Int(bytes[i]),Int(bytes[i+1]),Int(bytes[i+2]))
    }
    static func main() async throws {
        let original = AVAssetImageGenerator(asset: AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1])))
        let exported = AVAssetImageGenerator(asset: AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[2])))
        for generator in [original,exported] { generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero }
        let time = CMTime(seconds:0.5,preferredTimescale:60000)
        let source = try await original.image(at:time), output = try await exported.image(at:time)
        let sourceRed = pixel(source.image,x:0.68,y:0.5), rotated = pixel(output.image,x:0.68,y:0.5)
        let sourceClear = pixel(source.image,x:0.78,y:0.5), clear = pixel(output.image,x:0.78,y:0.5)
        let delta = max(abs(sourceClear.0-clear.0),abs(sourceClear.1-clear.1),abs(sourceClear.2-clear.2))
        print("source_time=\(source.actualTime.seconds) export_time=\(output.actualTime.seconds) source_sample=\(sourceRed) rotated_sample=\(rotated) transparent_delta=\(delta)")
        guard abs(source.actualTime.seconds-output.actualTime.seconds) <= 1.0/30,
              rotated.0 >= 160, rotated.1 <= 100, rotated.2 <= 100,
              !(sourceRed.0 >= 160 && sourceRed.1 <= 100 && sourceRed.2 <= 100), delta <= 35 else { fatalError("Rotated overlay or alpha mismatch") }
        print("PASS rotated sticker sample and transparent border; other angles unverified")
    }
}
