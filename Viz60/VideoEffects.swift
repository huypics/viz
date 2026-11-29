import Foundation
import AVFoundation
import Metal
import MetalPetal
import QuartzCore
import CoreImage
import CoreImage.CIFilterBuiltins

/// Shared, immutable preview and export parameters.
struct VideoEffectSettings: Equatable {
    var brightness: Float = 0.06
    var contrast: Float = 1.08
    var saturation: Float = 1.12
    var filterName: String? = nil
    var lutIntensity: Float = 1

    func applying(to image: MTIImage) -> MTIImage {
        image.adjusting(brightness: brightness)
            .adjusting(contrast: contrast)
            .adjusting(saturation: saturation)
    }
}

private final class EffectInstruction: NSObject, AVVideoCompositionInstructionProtocol {
    let timeRange: CMTimeRange
    let trackID: CMPersistentTrackID
    let settings: VideoEffectSettings
    let transform: CGAffineTransform
    let canvas: CGSize?
    let framing: ClipFraming
    let overlays: [VisualOverlayResource]
    let transitionDuration: Double
    let enablePostProcessing = false
    // Frame timing belongs to the composition, including duplicate source
    // frames when exporting 30 fps media at 60 fps. Returning false lets
    // AVFoundation omit unchanged frames and silently retain the source FPS.
    let containsTweening = true
    let passthroughTrackID = kCMPersistentTrackID_Invalid
    var requiredSourceTrackIDs: [NSValue]? { [NSNumber(value: trackID)] }
    init(trackID: CMPersistentTrackID, timeRange: CMTimeRange, settings: VideoEffectSettings, transform: CGAffineTransform, canvas: CGSize? = nil, framing: ClipFraming = ClipFraming(), overlays: [VisualOverlayResource] = [], transitionDuration: Double = 0) {
        self.trackID = trackID; self.settings = settings; self.transform = transform; self.canvas = canvas
        self.overlays = overlays; self.framing = framing; self.transitionDuration = transitionDuration
        self.timeRange = timeRange
    }
}

/// AVFoundation owns input/output buffers until the request is finished. All GPU work
/// is serialized; renderContext.newPixelBuffer() obtains the correctly sized output.
final class EffectCompositor: NSObject, AVVideoCompositing {
    private let queue = DispatchQueue(label: "studio.viz60.effect-compositor", qos: .userInitiated)
    private let cancellationLock = NSLock()
    private var generation = 0
    private var context: MTIContext?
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
    func cancelAllPendingVideoCompositionRequests() {
        cancellationLock.lock(); generation += 1; cancellationLock.unlock()
    }
    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        cancellationLock.lock(); let requestGeneration = generation; cancellationLock.unlock()
        queue.async {
            self.cancellationLock.lock(); let cancelled = requestGeneration != self.generation; self.cancellationLock.unlock()
            guard !cancelled else { request.finishCancelledRequest(); return }
            do {
                guard let instruction = request.videoCompositionInstruction as? EffectInstruction,
                      let input = request.sourceFrame(byTrackID: instruction.trackID),
                      let output = request.renderContext.newPixelBuffer() else { throw VideoEffects.EffectError.noSource }
                if self.context == nil {
                    guard let device = MTLCreateSystemDefaultDevice() else { throw VideoEffects.EffectError.noDevice }
                    self.context = try MTIContext(device: device)
                }
                guard let context = self.context else { throw VideoEffects.EffectError.noDevice }
                let settings = instruction.settings
                let gradedSource: MTIImage
                if let filterName = settings.filterName, let filter = VizFilmFilter(rawValue: filterName), settings.lutIntensity > 0 {
                    let original = CIImage(cvPixelBuffer: input)
                    let graded = filter.applying(to: original, strength: Double(settings.lutIntensity))
                    gradedSource = MTIImage(ciImage: graded.cropped(to: original.extent), isOpaque: true)
                } else {
                    gradedSource = MTIImage(cvPixelBuffer: input, alphaType: .alphaIsOne)
                }
                let clipDuration = instruction.timeRange.duration.seconds
                let clipTime = CMTimeSubtract(request.compositionTime, instruction.timeRange.start).seconds
                let fadeLength = min(max(0, instruction.transitionDuration), max(0, clipDuration / 2))
                let fadeIn = fadeLength > 0 ? min(1, max(0, clipTime / fadeLength)) : 1
                let fadeOut = fadeLength > 0 ? min(1, max(0, (clipDuration - clipTime) / fadeLength)) : 1
                let opacity = Float(min(fadeIn, fadeOut))
                let source: MTIImage
                if opacity < 0.999 {
                    let fade = MTIExposureFilter()
                    fade.inputImage = gradedSource
                    fade.exposure = log2(max(opacity, 0.0001))
                    source = fade.outputImage ?? gradedSource
                } else { source = gradedSource }
                let transform = instruction.transform
                var oriented: MTIImage
                if transform.isIdentity { oriented = source }
                else {
                    // AVFoundation uses a top-left image basis; MetalPetal's
                    // transform viewport is centered with the opposite Y axis.
                    let matrix = CGAffineTransform(a: transform.a, b: -transform.b,
                                                   c: -transform.c, d: transform.d, tx: 0, ty: 0)
                    let filter = MTITransformFilter()
                    filter.inputImage = source
                    filter.transform = CATransform3DMakeAffineTransform(matrix)
                    filter.viewport = filter.minimumEnclosingViewport
                    guard let result = filter.outputImage else { throw VideoEffects.EffectError.noSource }
                    oriented = result
                }
                let quarterTurns = instruction.framing.rotationQuarterTurns ?? 0
                guard (0...3).contains(quarterTurns) else { throw VideoEffects.EffectError.noSource }
                if quarterTurns != 0 {
                    let rotate = MTITransformFilter()
                    rotate.inputImage = oriented
                    rotate.transform = CATransform3DMakeRotation(-CGFloat(quarterTurns) * .pi / 2, 0, 0, 1)
                    rotate.viewport = rotate.minimumEnclosingViewport
                    guard let result = rotate.outputImage else { throw VideoEffects.EffectError.noSource }
                    oriented = result
                }
                let adjusted = settings.applying(to: oriented)
                var image: MTIImage
                if let canvas = instruction.canvas, adjusted.size != canvas || instruction.framing != ClipFraming() {
                    let framing = instruction.framing
                    guard framing.isValid else { throw VideoEffects.EffectError.noSource }
                    let sx = canvas.width / adjusted.size.width, sy = canvas.height / adjusted.size.height
                    let factor = (framing.fill ? max(sx, sy) : min(sx, sy)) * CGFloat(framing.zoom)
                    let fit = MTITransformFilter()
                    fit.inputImage = adjusted
                    // MetalPetal's viewport is centered and uses an upward Y axis.
                    fit.transform = CATransform3DMakeAffineTransform(CGAffineTransform(a: factor, b: 0, c: 0, d: factor,
                        tx: CGFloat(framing.x) * canvas.width, ty: -CGFloat(framing.y) * canvas.height))
                    fit.viewport = CGRect(x: -canvas.width / 2, y: -canvas.height / 2, width: canvas.width, height: canvas.height)
                    guard let result = fit.outputImage else { throw VideoEffects.EffectError.noSource }
                    image = result
                } else { image = adjusted }
                if let crop = instruction.framing.crop, let canvas = instruction.canvas, crop != CanvasCrop() {
                    guard crop.isValid else { throw VideoEffects.EffectError.noSource }
                    let rect = CGRect(x: crop.x * image.size.width, y: crop.y * image.size.height,
                                      width: min(crop.width, 1 - crop.x) * image.size.width,
                                      height: min(crop.height, 1 - crop.y) * image.size.height)
                    guard let cropped = image.cropped(to: rect), cropped.size.width > 0, cropped.size.height > 0 else {
                        throw VideoEffects.EffectError.noSource
                    }
                    let scale = min(canvas.width / cropped.size.width, canvas.height / cropped.size.height)
                    let fitCrop = MTITransformFilter()
                    fitCrop.inputImage = cropped
                    fitCrop.transform = CATransform3DMakeScale(scale, scale, 1)
                    fitCrop.viewport = CGRect(x: -canvas.width / 2, y: -canvas.height / 2, width: canvas.width, height: canvas.height)
                    guard let result = fitCrop.outputImage else { throw VideoEffects.EffectError.noSource }
                    image = result
                }
                let finalImage: MTIImage
                let active = instruction.overlays.filter {
                    CMTimeRangeContainsTime(CMTimeRange(start: $0.layer.start.time, duration: $0.layer.duration.time), time: request.compositionTime)
                }
                if active.isEmpty { finalImage = image }
                else {
                    let compositor = MultilayerCompositingFilter()
                    compositor.inputBackgroundImage = image
                    compositor.layers = try active.map { resource in
                        let overlay = try resource.image(at: request.compositionTime)
                        let textScale = resource.layer.content == .text ? (resource.layer.textScale ?? 1) : 1
                        let width = image.size.width * resource.layer.width * textScale
                        let height = width * overlay.size.height / overlay.size.width
                        return MultilayerCompositingFilter.Layer(content: overlay)
                            .frame(center: CGPoint(x: image.size.width * resource.layer.x, y: image.size.height * resource.layer.y), size: CGSize(width: width, height: height), layoutUnit: .pixel)
                            .rotation(Float(resource.layer.rotation))
                            .opacity(resource.opacity(at: request.compositionTime))
                    }
                    guard let composed = compositor.outputImage else { throw VideoEffects.EffectError.noSource }
                    finalImage = composed
                }
                try context.render(finalImage, to: output)
                self.cancellationLock.lock(); let cancelled = requestGeneration != self.generation; self.cancellationLock.unlock()
                if cancelled { request.finishCancelledRequest() } else { request.finish(withComposedVideoFrame: output) }
            } catch { request.finish(with: error) }
        }
    }
}

struct EffectSegment {
    let timeRange: CMTimeRange
    let settings: VideoEffectSettings
}

final class VideoEffects {
    enum EffectError: LocalizedError {
        case noDevice, noSource, unsupportedOrientation
        var errorDescription: String? {
            switch self {
            case .noDevice: return "Metal is unavailable on this device."
            case .noSource: return "No video frame is available for the filter."
            case .unsupportedOrientation: return "This video has an invalid or unsupported transform."
            }
        }
    }
    init() throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw EffectError.noDevice }
    }
    func timelineComposition(_ built: TimelineResult, settings: [VideoEffectSettings], framings: [ClipFraming]? = nil, overlays: [VisualOverlayResource] = []) async throws -> AVVideoComposition {
        let framing = framings ?? Array(repeating: ClipFraming(), count: built.segments.count)
        guard settings.count == built.segments.count, framing.count == built.segments.count, framing.allSatisfy(\.isValid), !built.segments.isEmpty else { throw EffectError.noSource }
        let composition = AVMutableVideoComposition()
        composition.customVideoCompositorClass = EffectCompositor.self
        composition.renderSize = built.canvas
        composition.frameDuration = built.frameDuration
        composition.instructions = zip(zip(built.segments, settings), framing).map { pair, frame in
            let (segment, setting) = pair
            return EffectInstruction(trackID: segment.trackID, timeRange: segment.timeRange, settings: setting, transform: segment.transform, canvas: built.canvas, framing: frame, overlays: overlays, transitionDuration: segment.transitionDuration)
        }
        return composition
    }
    func composition(asset: AVAsset, settings: VideoEffectSettings) async throws -> AVVideoComposition {
        let duration = try await asset.load(.duration)
        return try await composition(asset: asset, segments: [EffectSegment(timeRange: CMTimeRange(start: .zero, duration: duration), settings: settings)])
    }
    func composition(asset: AVAsset, segments: [EffectSegment]) async throws -> AVVideoComposition {
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw EffectError.noSource }
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
        let determinant = transform.a * transform.d - transform.b * transform.c
        guard bounds.width.isFinite, bounds.height.isFinite, bounds.width > 0, bounds.height > 0,
              abs(determinant) > 0.000001 else { throw EffectError.unsupportedOrientation }
        let rate = try await track.load(.nominalFrameRate)
        let composition = AVMutableVideoComposition()
        composition.customVideoCompositorClass = EffectCompositor.self
        composition.renderSize = CGSize(width: bounds.width.rounded(), height: bounds.height.rounded())
        composition.frameDuration = rate > 0 ? CMTime(seconds: 1 / Double(rate), preferredTimescale: 60000) : CMTime(value: 1, timescale: 30)
        composition.instructions = segments.map { EffectInstruction(trackID: track.trackID, timeRange: $0.timeRange, settings: $0.settings, transform: transform) }
        return composition
    }
}
