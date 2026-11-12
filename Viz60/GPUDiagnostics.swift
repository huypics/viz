#if DEBUG
import Foundation
import AVFoundation
import CoreVideo
import Metal
import MetalPetal

/// DEBUG-only diagnostic; inspection does not alter production decoding or rendering.
enum GPUDiagnostics {
    static func run(url: URL, report: URL) async {
        var lines: [String] = []
        do {
            guard let device = MTLCreateSystemDefaultDevice() else { throw Failure.noDevice }
            lines.append("device=\(device.name)")
            let asset = AVURLAsset(url: url)
            guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Failure.noVideo }
            for compatible in [false, true] {
                let reader = try AVAssetReader(asset: asset)
                var attributes: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                if compatible {
                    attributes[kCVPixelBufferIOSurfacePropertiesKey as String] = [:]
                    attributes[kCVPixelBufferMetalCompatibilityKey as String] = true
                }
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: attributes)
                guard reader.canAdd(output) else { throw Failure.reader }
                reader.add(output); guard reader.startReading(), let sample = output.copyNextSampleBuffer(), let buffer = CMSampleBufferGetImageBuffer(sample) else { throw reader.error ?? Failure.reader }
                let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer), format = CVPixelBufferGetPixelFormatType(buffer)
                let planes = CVPixelBufferGetPlaneCount(buffer)
                let backed = CVPixelBufferGetIOSurface(buffer) != nil
                var cache: CVMetalTextureCache?
                let cacheStatus = CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
                var texture: CVMetalTexture?
                let textureStatus = cache.map { CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, $0, buffer, nil, .bgra8Unorm, width, height, 0, &texture) } ?? -1
                lines.append("requestedCompatible=\(compatible) width=\(width) height=\(height) pixelFormat=\(format) planes=\(planes) IOSurface=\(backed) cacheCVReturn=\(cacheStatus) textureCVReturn=\(textureStatus)")
                do {
                    let context = try MTIContext(device: device)
                    let sourceImage = MTIImage(cvPixelBuffer: buffer, alphaType: .alphaIsOne)
                    let image = sourceImage.adjusting(brightness: 0.06).adjusting(contrast: 1.08).adjusting(saturation: 1.12)
                    let unfiltered = try context.makeCGImage(from: sourceImage)
                    let rendered = try context.makeCGImage(from: image)
                    lines.append("MetalPetalFrame=success \(rendered.width)x\(rendered.height) RGB_MAE=\(difference(unfiltered, rendered))")
                    let outputAttributes: [String: Any] = [kCVPixelBufferIOSurfacePropertiesKey as String: [:], kCVPixelBufferMetalCompatibilityKey as String: true, kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                    var destination: CVPixelBuffer?
                    let allocation = CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, outputAttributes as CFDictionary, &destination)
                    guard allocation == kCVReturnSuccess, let destination else { throw Failure.reader }
                    var destinationTexture: CVMetalTexture?
                    let destinationStatus = cache.map { CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, $0, destination, nil, .bgra8Unorm, width, height, 0, &destinationTexture) } ?? -1
                    try context.render(image, to: destination)
                    let roundtrip = try context.makeCGImage(from: MTIImage(cvPixelBuffer: destination, alphaType: .alphaIsOne))
                    lines.append("destinationAllocationCVReturn=\(allocation) destinationIOSurface=\(CVPixelBufferGetIOSurface(destination) != nil) destinationTextureCVReturn=\(destinationStatus) render=success roundtripRGB_MAE=\(difference(unfiltered, roundtrip))")
                } catch { let ns = error as NSError; lines.append("MetalPetalFrame=error domain=\(ns.domain) code=\(ns.code) underlying=\(String(describing: ns.userInfo[NSUnderlyingErrorKey]))") }
                reader.cancelReading()
            }
        } catch { lines.append("diagnostic error=\(error.localizedDescription)") }
        try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
    }
    static func difference(_ a: CGImage, _ b: CGImage) -> Double {
        func pixels(_ image: CGImage) -> [UInt8] {
            var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
            guard let ctx = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return bytes
        }
        let p = pixels(a), q = pixels(b)
        guard !p.isEmpty, p.count == q.count else { return .nan }
        var sum = 0, count = 0
        for i in stride(from: 0, to: p.count, by: 4) { for c in 0..<3 { sum += abs(Int(p[i+c]) - Int(q[i+c])); count += 1 } }
        return Double(sum) / Double(count)
    }
    enum Failure: Error { case noDevice, noVideo, reader }
}
#endif
