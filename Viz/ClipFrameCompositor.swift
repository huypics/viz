import CoreImage

/// Shared main-track crop, grade and project-space layer ordering.
nonisolated enum ClipFrameCompositor {
    static func render(_ source: CIImage, item: MainTrackItem, canvas: CGSize,
                       grade: VideoProject, before: Bool, time: Double,
                       images: ImageOverlayRenderer?, stickers: StickerRenderer?, texts: TextRenderer?) -> CIImage {
        var frame = source
        if let crop = item.crop { frame = ClipCropRenderer.apply(frame, crop: crop, degrees: item.rotationDegrees) }
        let angle = item.crop == nil ? CGFloat(item.rotationDegrees * .pi / 180) : 0
        if angle != 0 {
            let center = CGPoint(x: frame.extent.midX, y: frame.extent.midY)
            frame = frame.transformed(by: CGAffineTransform(translationX: -center.x, y: -center.y))
                .transformed(by: CGAffineTransform(rotationAngle: angle))
                .transformed(by: CGAffineTransform(translationX: center.x, y: center.y))
        }
        let factor = min(canvas.width / max(1, frame.extent.width), canvas.height / max(1, frame.extent.height))
        let fitted = frame.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
            .transformed(by: CGAffineTransform(translationX: (canvas.width - frame.extent.width * factor) / 2,
                                               y: (canvas.height - frame.extent.height * factor) / 2))
        let black = CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: canvas))
        let graded = FilterEngine.apply(fitted, project: grade, before: before).composited(over: black)
        let withImages = images?.draw(over: graded, at: time) ?? graded
        let withStickers = stickers?.draw(over: withImages, at: time) ?? withImages
        return texts?.draw(over: withStickers, at: time) ?? withStickers
    }
}
