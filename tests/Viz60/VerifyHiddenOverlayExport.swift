import AVFoundation
import CoreGraphics
import Foundation

@main struct VerifyHiddenOverlayExport {
    static func pixels(_ image: CGImage) -> [UInt8] {
        let w = 320, h = 320
        var bytes = [UInt8](repeating:0,count:w*h*4)
        let context = CGContext(data:&bytes,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image,in:CGRect(x:0,y:0,width:w,height:h)); return bytes
    }
    static func main() async throws {
        let source = AVAssetImageGenerator(asset:AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1])))
        let output = AVAssetImageGenerator(asset:AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[2])))
        for generator in [source,output] { generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero }
        let time = CMTime(seconds:0.5,preferredTimescale:60000)
        let a = try await source.image(at:time), b = try await output.image(at:time)
        let original = pixels(a.image), rendered = pixels(b.image)
        var sum = 0
        for i in stride(from:0,to:original.count,by:4) { for c in 0..<3 { sum += abs(Int(original[i+c])-Int(rendered[i+c])) } }
        let mae = Double(sum)/Double(320*320*3)
        print("source_time=\(a.actualTime.seconds) export_time=\(b.actualTime.seconds) RGB_MAE=\(mae)")
        guard abs(a.actualTime.seconds-b.actualTime.seconds) <= 1.0/30, mae <= 12 else { fatalError("Hidden overlay changed exported frame") }
        print("PASS hidden overlay fixture; other color spaces unverified")
    }
}
