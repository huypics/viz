import CoreImage
import CoreImage.CIFilterBuiltins
import AVFoundation

nonisolated enum FilterEngine {
    private static let thumbnailContext = CIContext(options: [.cacheIntermediates: false])
    static let names = ["Original", "Saigon Chrome", "Golden 200", "Pearl PQ", "Green Hill", "HDF", "Ancient Town", "Cenchrus", "Aphrodite", "Tokyo Alley", "Mars", "Monolism"]
    private static let lutNames = ["Saigon Chrome": "Saigon_Chrome", "Golden 200": "Golden_200", "Pearl PQ": "Pearl_PQ", "Aphrodite": "Aphrodite", "Tokyo Alley": "Tokyo_Alley", "Mars": "Mars"]

    static func thumbnail(data: Data, project: VideoProject) -> Data? {
        guard let input = CIImage(data: data),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return thumbnailContext.jpegRepresentation(of: apply(input, project: project),
                                                   colorSpace: colorSpace, options: [:])
    }

    static func apply(_ input: CIImage, project: VideoProject, before: Bool = false) -> CIImage {
        if before { return input }
        let extent = input.extent
        var result = input
        if project.intensity > 0, let graded: CIImage = {
            if let lut = lutNames[project.filter] { return LUTLibrary.apply(input, named: lut, inSRGB: true) }
            switch project.filter {
            case "Ancient Town": return PICSAdditionalFilters.applyAncientTown(to: input)
            case "Cenchrus": return PICSAdditionalFilters.applyBurGlass(to: input)
            case "Green Hill": return PICSAdditionalFilters.applyGreenHill(to: input)
            case "HDF": return LUTLibrary.apply(PICSAdditionalFilters.applyHDF(to: input), named: "HDF")
            case "Monolism": return LUTLibrary.apply(PICSAdditionalFilters.applyMonolism(to: input), named: "Monolism")
            default: return nil
            }
        }() {
            if project.intensity >= 1 { result = graded }
            else {
                let mix = CIFilter.dissolveTransition()
                mix.inputImage = input
                mix.targetImage = graded
                mix.time = Float(project.intensity)
                result = mix.outputImage ?? graded
            }
        }
        let a = project.adjustments
        if a.brightness != 0 {
            let f = CIFilter.exposureAdjust(); f.inputImage = result; f.ev = Float(a.brightness * 0.12)
            result = f.outputImage ?? result
        }
        if a.saturation != 0 || a.contrast != 0 {
            let f = CIFilter.colorControls(); f.inputImage = result
            f.saturation = Float(1 + a.saturation * 0.08)
            f.contrast = Float(1 + a.contrast * 0.06)
            result = f.outputImage ?? result
        }
        if a.shadows != 0 {
            let f = CIFilter.toneCurve(); f.inputImage = result
            f.point0 = CGPoint(x: 0, y: 0)
            f.point1 = CGPoint(x: 0.25, y: 0.25 + a.shadows * 0.023)
            f.point2 = CGPoint(x: 0.5, y: 0.5 + a.shadows * 0.004)
            f.point3 = CGPoint(x: 0.75, y: 0.75)
            f.point4 = CGPoint(x: 1, y: 1)
            result = f.outputImage ?? result
        }
        if a.vibrance != 0 {
            let f = CIFilter.vibrance(); f.inputImage = result; f.amount = Float(a.vibrance * 0.16)
            result = f.outputImage ?? result
        }
        if a.grain > 0, let noise = CIFilter.randomGenerator().outputImage {
            let mono = CIFilter.colorControls(); mono.inputImage = noise; mono.saturation = 0
            let amount = CGFloat(a.grain * 0.036)
            let matrix = CIFilter.colorMatrix(); matrix.inputImage = (mono.outputImage ?? noise).cropped(to: extent)
            matrix.rVector = CIVector(x: amount, y: 0, z: 0, w: 0)
            matrix.gVector = CIVector(x: 0, y: amount, z: 0, w: 0)
            matrix.bVector = CIVector(x: 0, y: 0, z: amount, w: 0)
            matrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            let center = (1 - amount) * 0.5
            matrix.biasVector = CIVector(x: center, y: center, z: center, w: 0)
            let f = CIFilter.softLightBlendMode(); f.inputImage = matrix.outputImage; f.backgroundImage = result
            result = f.outputImage ?? result
        }
        if a.softness > 0 {
            let blur = CIFilter.gaussianBlur(); blur.inputImage = result.clampedToExtent()
            blur.radius = Float(1 + a.softness * 0.66)
            let f = CIFilter.dissolveTransition(); f.inputImage = result
            f.targetImage = (blur.outputImage ?? result).cropped(to: extent)
            f.time = Float(a.softness * 0.048)
            result = f.outputImage ?? result
        }
        return result.cropped(to: extent)
    }

    static func composition(for project: VideoProject, asset: AVAsset, before: Bool = false, outputShortSide: Int? = nil) async throws -> AVMutableVideoComposition {
        let overlays = project.imageOverlays.isEmpty ? nil : ImageOverlayRenderer(project: project)
        let stickers = project.stickerLayers.isEmpty ? nil : StickerRenderer(project: project)
        let texts = project.textLayers.isEmpty ? nil : TextRenderer(layers: project.textLayers)
        let handler: @Sendable (AVAsynchronousCIImageFilteringRequest) -> Void = { request in
            let image = apply(request.sourceImage, project: project, before: before)
            let sourceTime = request.compositionTime.seconds * max(0.1, project.speed)
            let degrees = project.effectiveRotationDegrees
            let quarter = (degrees / 90).rounded()
            let exactQuarter = abs(degrees / 90 - quarter) < 0.0001
            let canvas: CIImage
            if let crop = project.crop {
                let clipped = ClipCropRenderer.apply(image, crop: crop, degrees: degrees)
                let factor = min(image.extent.width / max(1, clipped.extent.width), image.extent.height / max(1, clipped.extent.height))
                let fitted = clipped.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
                    .transformed(by: CGAffineTransform(translationX: image.extent.minX + (image.extent.width - clipped.extent.width * factor) / 2,
                                                       y: image.extent.minY + (image.extent.height - clipped.extent.height * factor) / 2))
                canvas = fitted.composited(over: CIImage(color: .black).cropped(to: image.extent)).cropped(to: image.extent)
            }
            else if abs(degrees.truncatingRemainder(dividingBy: 360)) < 0.0001 { canvas = image }
            else if exactQuarter {
                let rotated = image.transformed(by: CGAffineTransform(rotationAngle: CGFloat(degrees) * .pi / 180))
                canvas = rotated.transformed(by: CGAffineTransform(translationX: -rotated.extent.minX, y: -rotated.extent.minY))
            } else {
                let center = CGPoint(x: image.extent.midX, y: image.extent.midY)
                let rotated = image
                    .transformed(by: CGAffineTransform(translationX: -center.x, y: -center.y))
                    .transformed(by: CGAffineTransform(rotationAngle: CGFloat(degrees) * .pi / 180))
                    .transformed(by: CGAffineTransform(translationX: center.x, y: center.y))
                let background = CIImage(color: .black).cropped(to: image.extent)
                canvas = rotated.composited(over: background).cropped(to: image.extent)
            }
            let layered = overlays?.draw(over: canvas, at: sourceTime) ?? canvas
            let decorated = stickers?.draw(over: layered, at: sourceTime) ?? layered
            let output = texts?.draw(over: decorated, at: sourceTime) ?? decorated
            if let outputShortSide {
                let factor = CGFloat(outputShortSide) / max(1, min(output.extent.width, output.extent.height))
                let scaled = output.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
                let normalized = scaled.transformed(by: CGAffineTransform(translationX: -scaled.extent.minX, y: -scaled.extent.minY))
                request.finish(with: normalized, context: nil)
            } else { request.finish(with: output, context: nil) }
        }
        let composition: AVMutableVideoComposition = try await withCheckedThrowingContinuation { continuation in
            AVMutableVideoComposition.videoComposition(with: asset, applyingCIFiltersWithHandler: handler) { result, error in
                if let result { continuation.resume(returning: result) }
                else { continuation.resume(throwing: error ?? NSError(domain: AVFoundationErrorDomain, code: -1)) }
            }
        }
        let quarter = (project.effectiveRotationDegrees / 90).rounded()
        if project.crop == nil && abs(project.effectiveRotationDegrees / 90 - quarter) < 0.0001 && abs(Int(quarter)) % 2 == 1 {
            composition.renderSize = CGSize(width: composition.renderSize.height, height: composition.renderSize.width)
        }
        if let outputShortSide {
            let short = min(composition.renderSize.width, composition.renderSize.height)
            let factor = CGFloat(outputShortSide) / max(1, short)
            func even(_ value: CGFloat) -> CGFloat { CGFloat(Int((value / 2).rounded()) * 2) }
            composition.renderSize = CGSize(width: even(composition.renderSize.width * factor),
                                            height: even(composition.renderSize.height * factor))
        }
        // The H.264 export is SDR. Convert HLG/PQ sources before the shared preview/export
        // filter handler so both paths receive Rec.709-tagged frames.
        composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        return composition
    }
}
