import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO

/// Loads bounded-size images once per composition and samples them at timeline time.
nonisolated final class ImageOverlayRenderer: @unchecked Sendable {
    private let layers: [ImageOverlayLayer]
    private let images: [UUID: CGImage]

    init(project: VideoProject) {
        layers = project.imageOverlays
        var loaded: [UUID: CGImage] = [:]
        for layer in layers {
            let url = ProjectStore.audioURL(for: project, filename: layer.filename)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { continue }
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                            kCGImageSourceCreateThumbnailWithTransform: true,
                                            kCGImageSourceThumbnailMaxPixelSize: 2160]
            loaded[layer.id] = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }
        images = loaded
    }

    func draw(over base: CIImage, at seconds: Double) -> CIImage {
        var result = base
        for layer in layers where seconds >= layer.start && seconds < layer.end {
            guard let image = images[layer.id] else { continue }
            var overlay = CIImage(cgImage: image)
            let scale = base.extent.width * layer.width / max(1, overlay.extent.width)
            let angle = layer.rotation * .pi / 180
            let a = scale * cos(angle), b = scale * sin(angle)
            let c = -scale * sin(angle), d = scale * cos(angle)
            let x = base.extent.minX + base.extent.width * layer.centerX
            let y = base.extent.minY + base.extent.height * (1 - layer.centerY)
            overlay = overlay.transformed(by: CGAffineTransform(a: a, b: b, c: c, d: d,
                tx: x - a * overlay.extent.midX - c * overlay.extent.midY,
                ty: y - b * overlay.extent.midX - d * overlay.extent.midY))
            if layer.opacity < 1 {
                let alpha = CIFilter.colorMatrix()
                alpha.inputImage = overlay
                alpha.aVector = CIVector(x: 0, y: 0, z: 0, w: layer.opacity)
                overlay = alpha.outputImage ?? overlay
            }
            let composite = CIFilter.sourceOverCompositing()
            composite.inputImage = overlay
            composite.backgroundImage = result
            result = composite.outputImage ?? result
        }
        return result.cropped(to: base.extent)
    }
}
