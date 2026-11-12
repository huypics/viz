#if DEBUG
import Foundation
import AVFoundation
import CoreVideo
import Metal
import MetalPetal

/// Diagnostic only. This is not installed in the production preview/export path.
final class GPUProbeInstruction: NSObject, AVVideoCompositionInstructionProtocol {
    let timeRange: CMTimeRange
    let trackID: CMPersistentTrackID
    let enablePostProcessing = false
    let containsTweening = false
    let passthroughTrackID = kCMPersistentTrackID_Invalid
    var requiredSourceTrackIDs: [NSValue]? { [NSNumber(value: trackID)] }
    init(trackID: CMPersistentTrackID, duration: CMTime) { self.trackID = trackID; timeRange = CMTimeRange(start: .zero, duration: duration) }
}
final class GPUProbeCompositor: NSObject, AVVideoCompositing {
    private let queue = DispatchQueue(label: "viz60.gpu-probe")
    private var context: MTIContext?
    private var device: MTLDevice?
    private var recorded = false
    let sourcePixelBufferAttributes: [String: any Sendable]? = [
        kCVPixelBufferPixelFormatTypeKey as String: [kCVPixelFormatType_32BGRA],
        kCVPixelBufferMetalCompatibilityKey as String: true,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: String]()
    ]
    let requiredPixelBufferAttributesForRenderContext: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferMetalCompatibilityKey as String: true,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: String]()
    ]
    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {}
    private func details(_ label: String, _ pixel: CVPixelBuffer, _ device: MTLDevice) -> String {
        let width = CVPixelBufferGetWidth(pixel), height = CVPixelBufferGetHeight(pixel)
        var cache: CVMetalTextureCache?
        let cacheStatus = CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        var texture: CVMetalTexture?
        let textureStatus = cache.map { CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, $0, pixel, nil, .bgra8Unorm, width, height, 0, &texture) } ?? -1
        return "\(label): format=\(CVPixelBufferGetPixelFormatType(pixel)) size=\(width)x\(height) planes=\(CVPixelBufferGetPlaneCount(pixel)) IOSurface=\(CVPixelBufferGetIOSurface(pixel) != nil) cacheCVReturn=\(cacheStatus) textureCVReturn=\(textureStatus)"
    }
    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        queue.async {
            do {
                guard let instruction = request.videoCompositionInstruction as? GPUProbeInstruction,
                      let input = request.sourceFrame(byTrackID: instruction.trackID),
                      let output = request.renderContext.newPixelBuffer(),
                      let device = self.device ?? MTLCreateSystemDefaultDevice() else { throw NSError(domain: "Viz60GPUProbe", code: 1) }
                self.device = device
                if self.context == nil { self.context = try MTIContext(device: device) }
                guard let context = self.context else { throw NSError(domain: "Viz60GPUProbe", code: 2) }
                if !self.recorded {
                    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    let text = "device=\(device.name)\n" + self.details("source", input, device) + "\n" + self.details("destination", output, device)
                    try? text.write(to: docs.appendingPathComponent("gpu-compositor.txt"), atomically: true, encoding: .utf8)
                    self.recorded = true
                }
                let image = MTIImage(cvPixelBuffer: input, alphaType: .alphaIsOne).adjusting(brightness: 0.06).adjusting(contrast: 1.08).adjusting(saturation: 1.12)
                try context.render(image, to: output)
                request.finish(withComposedVideoFrame: output)
            } catch {
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let ns = error as NSError
                let line = "\nerror domain=\(ns.domain) code=\(ns.code) underlying=\(String(describing: ns.userInfo[NSUnderlyingErrorKey]))"
                let url = docs.appendingPathComponent("gpu-compositor.txt")
                let previous = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                try? (previous + line).write(to: url, atomically: true, encoding: .utf8)
                request.finish(with: error)
            }
        }
    }
}
enum GPUCompositorProbe {
    static func run(url: URL, report: URL) async {
        do {
            let asset = AVURLAsset(url: url)
            guard let track = try await asset.loadTracks(withMediaType: .video).first else { return }
            let duration = try await asset.load(.duration)
            let size = try await track.load(.naturalSize)
            let composition = AVMutableVideoComposition()
            composition.customVideoCompositorClass = GPUProbeCompositor.self
            composition.renderSize = size
            composition.frameDuration = CMTime(value: 1, timescale: 30)
            composition.instructions = [GPUProbeInstruction(trackID: track.trackID, duration: duration)]
            guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else { return }
            export.videoComposition = composition
            export.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: 1, preferredTimescale: 600))
            let output = report.deletingLastPathComponent().appendingPathComponent("gpu-probe-output.mp4")
            try? FileManager.default.removeItem(at: output)
            try await export.export(to: output, as: .mp4)
            let previous = (try? String(contentsOf: report, encoding: .utf8)) ?? ""
            try? (previous + "\nexport=success").write(to: report, atomically: true, encoding: .utf8)
        } catch {
            let previous = (try? String(contentsOf: report, encoding: .utf8)) ?? ""
            let ns = error as NSError
            try? (previous + "\nexport error=\(ns.domain):\(ns.code) underlying=\(String(describing: ns.userInfo[NSUnderlyingErrorKey]))").write(to: report, atomically: true, encoding: .utf8)
        }
    }
}
#endif
