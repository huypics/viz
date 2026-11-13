import AVFoundation
import CoreGraphics
import Foundation
import Vision

@main struct VerifyOverlayImageExport {
    static func pixels(_ image: CGImage) -> [UInt8] {
        let w = 320, h = 320
        var bytes = [UInt8](repeating: 0, count: w*h*4)
        let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .high; context.draw(image, in: CGRect(x:0,y:0,width:w,height:h))
        return bytes
    }
    static func pixel(_ image: CGImage, x: Double, y: Double) -> (Int, Int, Int) {
        let w = 320, h = 320
        let bytes = pixels(image)
        let i = (Int(y*Double(h))*w + Int(x*Double(w)))*4
        return (Int(bytes[i]),Int(bytes[i+1]),Int(bytes[i+2]))
    }
    static func main() async throws {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1])))
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        for (time, green) in [(0.1,true),(0.3,false),(0.7,true),(0.9,false)] {
            let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
            let red = pixel(frame.image,x:0.12,y:0.5), animation = pixel(frame.image,x:0.5,y:0.5), transparent = pixel(frame.image,x:0.325,y:0.5)
            print("requested=\(time) actual=\(frame.actualTime.seconds) red=\(red) animated=\(animation) transparent=\(transparent)")
            guard abs(frame.actualTime.seconds-time) <= 1.0/30, red.0 >= 160 && red.1 <= 100 && red.2 <= 100,
                  transparent.0 >= 160 && transparent.1 <= 100 && transparent.2 <= 100 else { fatalError("Static/alpha mismatch") }
            if green { guard animation.1 >= 150 && animation.0 <= 110 && animation.2 <= 110 else { fatalError("Expected green GIF frame") } }
            else { guard animation.2 >= 150 && animation.0 <= 110 && animation.1 <= 110 else { fatalError("Expected blue GIF frame") } }
            if CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "multi" {
                let top = pixel(frame.image,x:0.38,y:0.5)
                print("top_sticker=\(top)")
                guard top.0 >= 160 && top.1 <= 100 && top.2 <= 100 else { fatalError("Expected top red sticker above GIF") }
            }
        }
        if CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "multi" {
            for (time, needsSecond) in [(0.5,false),(1.5,true)] {
                let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000))
                let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate; request.usesLanguageCorrection = false
                try VNImageRequestHandler(cgImage: frame.image, options: [:]).perform([request])
                let recognized = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string.uppercased() }.joined(separator: " ")
                print("time=\(frame.actualTime.seconds) recognized_text=\(recognized)")
                guard abs(frame.actualTime.seconds-time) <= 1.0/30, recognized.contains("FIRST"), recognized.contains("SECOND") == needsSecond else { fatalError("Text layers do not match their expected timing") }
                if needsSecond {
                    let boxes = (request.results ?? []).compactMap { observation -> (String, CGFloat)? in
                        guard let text = observation.topCandidates(1).first?.string.uppercased() else { return nil }
                        return (text, observation.boundingBox.midY)
                    }
                    guard let first = boxes.first(where: { $0.0.contains("FIRST") })?.1,
                          let second = boxes.first(where: { $0.0.contains("SECOND") })?.1 else { fatalError("Missing text boxes") }
                    print("vision_y_first=\(first) vision_y_second=\(second)")
                    guard abs(first - 0.8) <= 0.15, abs(second - 0.2) <= 0.15 else { fatalError("Text vertical position is incorrect") }
                }
            }
        }
        if CommandLine.arguments.count > 2 {
            let source = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2])))
            source.requestedTimeToleranceBefore = .zero; source.requestedTimeToleranceAfter = .zero
            let multi = CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "multi"
            let a = try await source.image(at: CMTime(seconds: multi ? 1.5 : 0.5, preferredTimescale: 60000))
            let b = try await generator.image(at: CMTime(seconds: multi ? 4.5 : 3.5, preferredTimescale: 60000))
            let original = pixels(a.image), rendered = pixels(b.image)
            var sum = 0
            for i in stride(from: 0, to: original.count, by: 4) { for j in 0..<3 { sum += abs(Int(original[i+j])-Int(rendered[i+j])) } }
            let mae = Double(sum) / Double(320*320*3)
            print("after overlay source=\(a.actualTime.seconds) export=\(b.actualTime.seconds) RGB_MAE=\(mae)")
            guard abs((b.actualTime.seconds - 3) - a.actualTime.seconds) <= 1.0/30, mae <= 12 else { fatalError("Overlay expiry or timing mismatch") }
        }
        print("PASS decoded fixture colors and alpha; broad GIF compatibility not established")
    }
}
