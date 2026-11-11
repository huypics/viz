import CoreImage

/// Shared Core Image geometry for the crop editor and the main-track compositor.
/// The crop viewport is inscribed in the rotated source, avoiding empty corners.
nonisolated enum ClipCropRenderer {
    static func apply(_ input: CIImage, crop: ClipCrop, degrees: Double) -> CIImage {
        let source = input.extent
        guard source.width > 0, source.height > 0, source.width.isFinite, source.height.isFinite else { return input }
        let normalized = input.transformed(by: CGAffineTransform(translationX: -source.minX, y: -source.minY))
        let width = source.width, height = source.height
        let angle = CGFloat(degrees.isFinite ? degrees : 0) * .pi / 180
        let c = abs(cos(angle)), s = abs(sin(angle))
        let requested = crop.aspect == .custom ? crop.customRatio : (crop.aspect.ratio ?? Double(width / height))
        let ratio = CGFloat(requested.isFinite ? min(10, max(0.1, requested)) : 1)
        let zoom = CGFloat(crop.zoom.isFinite ? min(10, max(1, crop.zoom)) : 1)
        let viewportHeight = min(width / max(0.0001, ratio * c + s), height / max(0.0001, ratio * s + c)) / zoom
        let viewportWidth = viewportHeight * ratio
        let marginX = max(0, (width - viewportWidth * c - viewportHeight * s) / 2)
        let marginY = max(0, (height - viewportWidth * s - viewportHeight * c) / 2)
        let ox = CGFloat(crop.offsetX.isFinite ? min(1, max(-1, crop.offsetX)) : 0) * marginX
        let oy = CGFloat(crop.offsetY.isFinite ? min(1, max(-1, crop.offsetY)) : 0) * marginY
        let rotated = normalized.transformed(by: CGAffineTransform(translationX: -width / 2, y: -height / 2))
            .transformed(by: CGAffineTransform(rotationAngle: angle))
        let centerX = ox * cos(angle) - oy * sin(angle)
        let centerY = ox * sin(angle) + oy * cos(angle)
        let bounds = CGRect(x: centerX - viewportWidth / 2, y: centerY - viewportHeight / 2,
                            width: viewportWidth, height: viewportHeight)
        return rotated.cropped(to: bounds).transformed(by: CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY))
    }
}
