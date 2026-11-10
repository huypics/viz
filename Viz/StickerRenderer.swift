import CoreImage
import CoreImage.CIFilterBuiltins
import DotLottie
import Foundation
import UIKit

enum StickerError: LocalizedError {
    case unsupported
    var errorDescription: String? { "This sticker cannot be animated in the exported video." }
}

/// Samples the Lottie player at composition time for both preview and MP4 export.
/// The lock protects mutable decoder state when AVFoundation requests frames concurrently.
nonisolated final class StickerRenderer: @unchecked Sendable {
    private let lock = NSLock()
    private let project: VideoProject
    private var players: [UUID: DotLottieAnimation] = [:]
    private var stills: [UUID: CGImage] = [:]
    private var gifs: [UUID: AnimatedGIF] = [:]

    init(project: VideoProject) {
        self.project = project
        for layer in project.stickerLayers {
            let url = ProjectStore.audioURL(for: project, filename: layer.filename)
            guard let data = try? Data(contentsOf: url), data.count < 20_000_000 else { continue }
            if ["png", "jpg", "jpeg"].contains(url.pathExtension.lowercased()) {
                stills[layer.id] = UIImage(data: data)?.cgImage
            } else if url.pathExtension.lowercased() == "gif" {
                gifs[layer.id] = try? AnimatedGIF(data: data)
            } else {
                players[layer.id] = DotLottieAnimation(lottieData: data, config: AnimationConfig(autoplay: false, loop: false, width: 256, height: 256))
            }
        }
    }

    func draw(over base: CIImage, at seconds: Double) -> CIImage {
        lock.lock()
        defer { lock.unlock() }
        var result = base
        for layer in project.stickerLayers where seconds >= layer.start && seconds < layer.end {
            let image: CGImage
            if let still = stills[layer.id] { image = still }
            else if let gif = gifs[layer.id], let frame = gif.frame(at: seconds - layer.start, loop: layer.loop) { image = frame }
            else if let player = players[layer.id] {
                let count = player.totalFrames()
                let duration = Double(player.duration()) / 1000
                guard count > 0, duration > 0 else { continue }
                let elapsed = seconds - layer.start
                let phase = layer.loop ? elapsed.truncatingRemainder(dividingBy: duration) : min(elapsed, duration - 0.001)
                let frame = Float(phase / duration) * count
                player.setFrame(frame: min(count - 1, max(0, frame)))
                guard let rendered = player.frameImage() else { continue }
                image = rendered
            } else { continue }
            var sticker = CIImage(cgImage: image)
            let scale = base.extent.width * layer.width / max(1, sticker.extent.width)
            let angle = layer.rotation * .pi / 180
            let a = scale * cos(angle), b = scale * sin(angle)
            let c = -scale * sin(angle), d = scale * cos(angle)
            let targetX = base.extent.minX + base.extent.width * layer.centerX
            let targetY = base.extent.minY + base.extent.height * (1 - layer.centerY)
            let transform = CGAffineTransform(a: a, b: b, c: c, d: d,
                                              tx: targetX - a * sticker.extent.midX - c * sticker.extent.midY,
                                              ty: targetY - b * sticker.extent.midX - d * sticker.extent.midY)
            sticker = sticker.transformed(by: transform)
            if layer.opacity < 1 {
                let alpha = CIFilter.colorMatrix()
                alpha.inputImage = sticker
                alpha.aVector = CIVector(x: 0, y: 0, z: 0, w: layer.opacity)
                sticker = alpha.outputImage ?? sticker
            }
            let composite = CIFilter.sourceOverCompositing()
            composite.inputImage = sticker
            composite.backgroundImage = result
            result = composite.outputImage ?? result
        }
        return result.cropped(to: base.extent)
    }
}
