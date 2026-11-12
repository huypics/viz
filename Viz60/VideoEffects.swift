import Foundation
import AVFoundation
import Metal
import MetalPetal

/// One immutable definition is used for both player and export compositions.
struct VideoEffectSettings: Equatable {
    var brightness: Float = 0.06
    var contrast: Float = 1.08
    var saturation: Float = 1.12
}
final class VideoEffects {
    enum EffectError: LocalizedError {
        case noDevice, noSource
        var errorDescription: String? {
            switch self { case .noDevice: return "Metal is unavailable on this device."; case .noSource: return "No video frame is available for the filter." }
        }
    }
    private let context: MTIContext
    private let queue = DispatchQueue(label: "studio.viz60.effects", qos: .userInitiated)
    init() throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw EffectError.noDevice }
        let options = MTIContextOptions()
        options.coreVideoMetalTextureBridgeClass = MTICVMetalTextureCache.self
        context = try MTIContext(device: device, options: options)
    }
    func composition(asset: AVAsset, settings: VideoEffectSettings) async throws -> AVVideoComposition {
        _ = try await asset.load(.duration)
        guard !(try await asset.loadTracks(withMediaType: .video)).isEmpty else { throw EffectError.noSource }
        let composition = MTIVideoComposition(asset: asset, context: context, queue: queue) { request in
            guard let image = request.anySourceImage else { throw EffectError.noSource }
            return image.adjusting(brightness: settings.brightness)
                .adjusting(contrast: settings.contrast)
                .adjusting(saturation: settings.saturation)
        }
        return composition.makeAVVideoComposition()
    }
}
