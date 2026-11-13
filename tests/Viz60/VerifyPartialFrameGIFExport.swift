import AVFoundation
import CoreGraphics
import Foundation

@main struct VerifyPartialFrameGIFExport {
    static func main() async throws {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1])))
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        let finite = CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "finite"
        let samples = finite ? [(0.1, false), (0.3, true), (0.5, false), (0.7, true), (1.1, true)] : [(0.1, false), (0.3, true), (0.5, false)]
        for (time, greenLeft) in samples {
            let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
            let w = 320, h = 320
            var bytes = [UInt8](repeating: 0, count: w*h*4)
            let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(frame.image, in: CGRect(x:0,y:0,width:w,height:h))
            func pixel(_ x: Double) -> (Int, Int, Int) {
                let i = (h/2*w + Int(x*Double(w)))*4
                return (Int(bytes[i]),Int(bytes[i+1]),Int(bytes[i+2]))
            }
            let left = pixel(0.4), right = pixel(0.6)
            print("requested=\(time) actual=\(frame.actualTime.seconds) left=\(left) right=\(right)")
            guard abs(frame.actualTime.seconds-time) <= 1.0/30, right.0 >= 160, right.1 <= 100, right.2 <= 100 else { fatalError("Previous GIF frame was not retained") }
            if greenLeft { guard left.1 >= 150 && left.0 <= 110 && left.2 <= 110 else { fatalError("Expected partial green update") } }
            else { guard left.0 >= 160 && left.1 <= 100 && left.2 <= 100 else { fatalError("Expected red GIF loop frame") } }
        }
        print("PASS partial-frame GIF fixture; other disposal modes remain unverified")
    }
}
