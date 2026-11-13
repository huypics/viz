import AVFoundation
import CoreGraphics
import Foundation
import Darwin

@main struct VerifyVFRBoundaryTiming {
    static func main() async throws {
        setbuf(stdout, nil)
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        var means: [Double] = []
        for requested in [0.48, 0.52] {
            let result = try await generator.image(at: CMTime(seconds: requested, preferredTimescale: 600))
            var data = [UInt8](repeating: 0, count: 4)
            let context = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(result.image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            let mean = Double(Int(data[0]) + Int(data[1]) + Int(data[2])) / 3
            print("requested=\(requested) actual=\(result.actualTime.seconds) mean=\(mean)")
            means.append(mean)
        }
        guard means[1] - means[0] >= 10 else { fatalError("VFR boundary was delayed past 0.52 s") }
        print("PASS VFR boundary is visible within 20 ms")
    }
}
