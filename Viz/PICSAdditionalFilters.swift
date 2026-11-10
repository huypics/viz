import CoreImage
import CoreImage.CIFilterBuiltins

// Adapted verbatim from the sibling PICS photo engine for Viz video frames.
// The LUT alone is neutral for HDF and Monolism; their Core Image recipes are essential.
nonisolated enum PICSAdditionalFilters {
    static func applyGreenHill(to image: CIImage) -> CIImage {
        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = 1
        controls.contrast = 1.04
        controls.brightness = 0.032
        var result = controls.outputImage ?? image
        let temperature = CIFilter.temperatureAndTint()
        temperature.inputImage = result
        temperature.neutral = CIVector(x: 6500, y: 0)
        temperature.targetNeutral = CIVector(x: 6460, y: 0)
        result = temperature.outputImage ?? result
        let channels = CIFilter.colorMatrix()
        channels.inputImage = result
        channels.rVector = CIVector(x: 0.97, y: 0, z: 0, w: 0)
        channels.gVector = CIVector(x: 0, y: 1.08, z: 0, w: 0)
        channels.bVector = CIVector(x: 0, y: 0, z: 0.97, w: 0)
        channels.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        channels.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        result = channels.outputImage ?? result
        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = result
        vibrance.amount = 0.10
        result = vibrance.outputImage ?? result
        let sharpen = CIFilter.unsharpMask()
        sharpen.inputImage = result.clampedToExtent()
        sharpen.radius = 1.15
        sharpen.intensity = 0.24
        return LUTLibrary.apply((sharpen.outputImage ?? result).cropped(to: image.extent), named: "Green_Hill")
    }
static func applyAncientTown(to image: CIImage) -> CIImage {
        let extent = image.extent

        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = 1.0
        controls.contrast = 1.08
        controls.brightness = 0.0
        var result = controls.outputImage ?? image

        let whiteBalance = CIFilter.temperatureAndTint()
        whiteBalance.inputImage = result
        whiteBalance.neutral = CIVector(x: 6500, y: 0)
        whiteBalance.targetNeutral = CIVector(x: 6410, y: 3)
        result = whiteBalance.outputImage ?? result

        let tone = CIFilter.toneCurve()
        tone.inputImage = result
        tone.point0 = CGPoint(x: 0.00, y: 0.000)
        tone.point1 = CGPoint(x: 0.22, y: 0.224) // Shadows +2
        tone.point2 = CGPoint(x: 0.50, y: 0.505)
        tone.point3 = CGPoint(x: 0.78, y: 0.796) // Highlights +8
        tone.point4 = CGPoint(x: 1.00, y: 1.000)
        result = (tone.outputImage ?? result).cropped(to: extent)

        result = LUTLibrary.apply(result, named: "Ancient_Town")

        // Add old Fuji-style film grain (+30% feel): fine monochrome grain,
        // weak but clearly visible, preserving detail and avoiding muddy haze.
        let noise = CIFilter.randomGenerator().outputImage ?? CIImage.empty()
        let monochrome = CIFilter.colorControls()
        monochrome.inputImage = noise
        monochrome.saturation = 0

        let grainStrength = CGFloat(0.240)
        let middle = (1 - grainStrength) * 0.5
        let shaped = CIFilter.colorMatrix()
        shaped.inputImage = (monochrome.outputImage ?? noise).cropped(to: extent)
        shaped.rVector = CIVector(x: grainStrength, y: 0, z: 0, w: 0)
        shaped.gVector = CIVector(x: 0, y: grainStrength, z: 0, w: 0)
        shaped.bVector = CIVector(x: 0, y: 0, z: grainStrength, w: 0)
        shaped.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        shaped.biasVector = CIVector(x: middle, y: middle, z: middle, w: 0)

        let grain = CIFilter.softLightBlendMode()
        grain.inputImage = shaped.outputImage
        grain.backgroundImage = result
        result = (grain.outputImage ?? result).cropped(to: extent)

        return result
    }

static func applyBurGlass(to image: CIImage) -> CIImage {
        let extent = image.extent

        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = 1.02
        controls.contrast = 1.04
        controls.brightness = 0.010
        var result = controls.outputImage ?? image

        let whiteBalance = CIFilter.temperatureAndTint()
        whiteBalance.inputImage = result
        whiteBalance.neutral = CIVector(x: 6500, y: 0)
        whiteBalance.targetNeutral = CIVector(x: 6180, y: 3)
        result = whiteBalance.outputImage ?? result

        let tone = CIFilter.toneCurve()
        tone.inputImage = result
        tone.point0 = CGPoint(x: 0.00, y: 0.000)
        tone.point1 = CGPoint(x: 0.22, y: 0.220)
        tone.point2 = CGPoint(x: 0.50, y: 0.500)
        tone.point3 = CGPoint(x: 0.78, y: 0.780)
        tone.point4 = CGPoint(x: 1.00, y: 0.998)
        result = (tone.outputImage ?? result).cropped(to: extent)

        let channels = CIFilter.colorMatrix()
        channels.inputImage = result
        channels.rVector = CIVector(x: 1.02, y: 0, z: 0, w: 0)
        channels.gVector = CIVector(x: 0, y: 1.00, z: 0, w: 0)
        channels.bVector = CIVector(x: 0, y: 0, z: 0.99, w: 0)
        channels.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        channels.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        result = (channels.outputImage ?? result).cropped(to: extent)

        result = LUTLibrary.apply(result, named: "Cenchrus")

        let grainNoise = CIFilter.randomGenerator().outputImage ?? CIImage.empty()
        let monochrome = CIFilter.colorControls()
        monochrome.inputImage = grainNoise
        monochrome.saturation = 0
        let grainStrength = CGFloat(0.08)
        let middle = (1 - grainStrength) * 0.5
        let shaped = CIFilter.colorMatrix()
        shaped.inputImage = (monochrome.outputImage ?? grainNoise).cropped(to: extent)
        shaped.rVector = CIVector(x: grainStrength, y: 0, z: 0, w: 0)
        shaped.gVector = CIVector(x: 0, y: grainStrength, z: 0, w: 0)
        shaped.bVector = CIVector(x: 0, y: 0, z: grainStrength, w: 0)
        shaped.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        shaped.biasVector = CIVector(x: middle, y: middle, z: middle, w: 0)
        let grain = CIFilter.softLightBlendMode()
        grain.inputImage = shaped.outputImage
        grain.backgroundImage = result
        result = (grain.outputImage ?? result).cropped(to: extent)

        let sharpen = CIFilter.unsharpMask()
        sharpen.inputImage = result.clampedToExtent()
        sharpen.radius = 1.0
        sharpen.intensity = 0.18
        result = (sharpen.outputImage ?? result).cropped(to: extent)

        return result
    }

static func applyHDF(to image: CIImage) -> CIImage {
        let extent = image.extent

        // Increase HDF light level by approximately 20% (2^0.263 ≈ 1.20).
        // Using exposure instead of multiplying the old 0.010 brightness value
        // makes the requested change visible and consistent across images.
        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = image
        exposure.ev = 0.263

        let controls = CIFilter.colorControls()
        controls.inputImage = exposure.outputImage ?? image
        controls.saturation = 0.95
        controls.contrast = 1.08
        controls.brightness = 0.010
        var result = controls.outputImage ?? image

        let recover = CIFilter.highlightShadowAdjust()
        recover.inputImage = result
        recover.highlightAmount = 0.72
        recover.shadowAmount = 0.176
        result = recover.outputImage ?? result

        // Slightly cool the global white balance to let warm practical lights stand out.
        let temperature = CIFilter.temperatureAndTint()
        temperature.inputImage = result
        temperature.neutral = CIVector(x: 6500, y: 0)
        temperature.targetNeutral = CIVector(x: 6200, y: 0)
        result = temperature.outputImage ?? result

        // Tiny RGB shaping for the HDF references: cleaner cyans/blues in shadows,
        // but keep skin and warm lamps pleasant.
        let channels = CIFilter.colorMatrix()
        channels.inputImage = result
        channels.rVector = CIVector(x: 1.01, y: 0, z: 0, w: 0)
        channels.gVector = CIVector(x: 0, y: 1.00, z: 0, w: 0)
        channels.bVector = CIVector(x: 0, y: 0, z: 1.035, w: 0)
        channels.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        channels.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        result = channels.outputImage ?? result

        // Lift blacks just a touch and keep mids airy; avoid a washed-out look.
        let curve = CIFilter.toneCurve()
        curve.inputImage = result
        curve.point0 = CGPoint(x: 0.00, y: 0.020)
        curve.point1 = CGPoint(x: 0.22, y: 0.215)
        curve.point2 = CGPoint(x: 0.50, y: 0.545)
        curve.point3 = CGPoint(x: 0.78, y: 0.825)
        curve.point4 = CGPoint(x: 1.00, y: 0.985)
        result = (curve.outputImage ?? result).cropped(to: extent)

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = result
        vibrance.amount = 0.08
        result = vibrance.outputImage ?? result

        // Signature diffusion: bloom bright sources without making the frame muddy.
        let bloom = CIFilter.bloom()
        bloom.inputImage = result.clampedToExtent()
        bloom.radius = 11.0
        bloom.intensity = 0.306
        result = (bloom.outputImage ?? result).cropped(to: extent)

        // HDF softness reduced by 10% from the previous recipe (0.198 -> 0.1782).
        // Keep highlight bloom and all other characteristics unchanged.
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = result.clampedToExtent()
        blur.radius = 0.1782
        result = (blur.outputImage ?? result).cropped(to: extent)

        // Put a bit of crispness back into edges so portraits and structures do not go mushy.
        let sharpen = CIFilter.unsharpMask()
        sharpen.inputImage = result.clampedToExtent()
        sharpen.radius = 0.78
        sharpen.intensity = 0.16
        result = (sharpen.outputImage ?? result).cropped(to: extent)

        // Subtle, almost invisible fine grain to keep the image from feeling too digital.
        let noise = CIFilter.randomGenerator()
        if let rawNoise = noise.outputImage {
            let neutral = CIFilter.colorControls()
            neutral.inputImage = rawNoise
            neutral.saturation = 0
            let fineNoise = (neutral.outputImage ?? rawNoise).cropped(to: extent)

            let amount: CGFloat = 0.012
            let grain = CIFilter.colorMatrix()
            grain.inputImage = fineNoise
            grain.rVector = CIVector(x: amount, y: 0, z: 0, w: 0)
            grain.gVector = CIVector(x: 0, y: amount, z: 0, w: 0)
            grain.bVector = CIVector(x: 0, y: 0, z: amount, w: 0)
            grain.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            let gray = (1 - amount) * 0.5
            grain.biasVector = CIVector(x: gray, y: gray, z: gray, w: 0)

            let blend = CIFilter.softLightBlendMode()
            blend.inputImage = grain.outputImage
            blend.backgroundImage = result
            result = (blend.outputImage ?? result).cropped(to: extent)
        }

        return result.cropped(to: extent)
    }

static func applyMonolism(to image: CIImage) -> CIImage {
        let extent = image.extent

        // Natural luminance conversion: retain detail before setting tone.
        let monochrome = CIFilter.colorControls()
        monochrome.inputImage = image
        monochrome.saturation = 0
        monochrome.contrast = 1.025
        monochrome.brightness = 0
        var result = monochrome.outputImage ?? image

        // Gentle recovery for the brightest reflections; no overall gray haze.
        // Keep the shadows intentionally dark for night/street photography.
        let recover = CIFilter.highlightShadowAdjust()
        recover.inputImage = result
        recover.highlightAmount = 0.90
        recover.shadowAmount = 0.045
        result = recover.outputImage ?? result

        // Controlled S-curve: deep blacks, detailed dark midtones, luminous
        // highlights without raising the black floor or hard-clipping whites.
        let curve = CIFilter.toneCurve()
        curve.inputImage = result
        curve.point0 = CGPoint(x: 0.00, y: 0.002)
        curve.point1 = CGPoint(x: 0.22, y: 0.165)
        curve.point2 = CGPoint(x: 0.50, y: 0.505)
        curve.point3 = CGPoint(x: 0.79, y: 0.825)
        curve.point4 = CGPoint(x: 1.00, y: 0.995)
        result = (curve.outputImage ?? result).cropped(to: extent)

        // Moderate micro-contrast: preserve brick, metal, foliage and fabric
        // texture without strong halos or artificial-looking oversharpening.
        let detail = CIFilter.unsharpMask()
        detail.inputImage = result.clampedToExtent()
        detail.radius = 0.85
        detail.intensity = 0.27
        result = (detail.outputImage ?? result).cropped(to: extent)

        // Subtle monochrome film grain. Shape neutral luma noise around gray,
        // then use soft light so the original edges remain visible.
        let noise = CIFilter.randomGenerator()
        if let rawNoise = noise.outputImage {
            let neutral = CIFilter.colorControls()
            neutral.inputImage = rawNoise
            neutral.saturation = 0
            let fineNoise = (neutral.outputImage ?? rawNoise).cropped(to: extent)

            let amount: CGFloat = 0.038
            let filmGrain = CIFilter.colorMatrix()
            filmGrain.inputImage = fineNoise
            filmGrain.rVector = CIVector(x: amount, y: 0, z: 0, w: 0)
            filmGrain.gVector = CIVector(x: 0, y: amount, z: 0, w: 0)
            filmGrain.bVector = CIVector(x: 0, y: 0, z: amount, w: 0)
            filmGrain.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            let gray = (1 - amount) * 0.5
            filmGrain.biasVector = CIVector(x: gray, y: gray, z: gray, w: 0)

            let blend = CIFilter.softLightBlendMode()
            blend.inputImage = filmGrain.outputImage
            blend.backgroundImage = result
            result = (blend.outputImage ?? result).cropped(to: extent)
        }

        return result.cropped(to: extent)
    }
}
