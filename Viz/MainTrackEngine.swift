import AVFoundation
import CoreImage
import ImageIO

struct MainTrackBuild {
    let composition: AVMutableComposition
    let audioMix: AVAudioMix
    let videoComposition: AVMutableVideoComposition
    let canvasSize: CGSize
}

enum MainTrackError: LocalizedError {
    case missingMedia(String), invalidMedia(String), cannotCreateTrack
    var errorDescription: String? {
        switch self {
        case .missingMedia(let name): "The clip \(name) is missing. Reimport it to continue."
        case .invalidMedia(let name): "The clip \(name) cannot be decoded on this device."
        case .cannotCreateTrack: "The video timeline could not be prepared."
        }
    }
}

/// Creates a composition in *project time*. The same composition and CI callback serve
/// AVPlayer and AVAssetExportSession. Image clips use a one-frame local proxy so AVFoundation
/// requests a frame throughout their scaled timeline interval; the original image stays intact.
@MainActor enum MainTrackEngine {
    private static var proxyTasks: [URL: Task<Void, Error>] = [:]

    private static func ensureStillProxy(imageURL: URL, destination: URL, canvas: CGSize) async throws {
        if let task = proxyTasks[destination] { try await task.value; return }
        if FileManager.default.fileExists(atPath: destination.path) { return }
        let task = Task.detached(priority: .userInitiated) {
            try await writeStillProxy(imageURL: imageURL, destination: destination, canvas: canvas)
        }
        proxyTasks[destination] = task
        defer { proxyTasks[destination] = nil }
        try await task.value
    }

    static func build(project: VideoProject, before: Bool = false, outputShortSide: Int? = nil,
                      fps: Int? = nil) async throws -> MainTrackBuild {
        let items = project.timelineItems
        guard !items.isEmpty else { throw MainTrackError.cannotCreateTrack }
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw MainTrackError.cannotCreateTrack
        }
        var cursor = 0.0
        var canvas = CGSize(width: 1080, height: 1920)
        var segmentInfo: [(end: Double, transform: CGAffineTransform, isProxy: Bool)] = []
        var audioInfo: [(track: AVCompositionTrack, start: Double, end: Double, volume: Double, fadeIn: Double, fadeOut: Double)] = []
        for (index, item) in items.enumerated() {
            try Task.checkCancellation()
            let url = ProjectStore.mediaURL(for: project, item: item)
            guard FileManager.default.fileExists(atPath: url.path) else { throw MainTrackError.missingMedia(item.filename) }
            let asset: AVURLAsset
            if item.kind == .image {
                let originalSize: CGSize?
                if index == 0 || item.crop != nil {
                    originalSize = try await Task.detached(priority: .utility) { try imageSize(url: url) }.value
                } else { originalSize = nil }
                if index == 0, let originalSize { canvas = originalSize }
                var proxySize = canvas
                if let originalSize, item.crop != nil {
                    // Keep the image's own aspect before cropping, rather than cropping
                    // a proxy already letterboxed into another clip's project canvas.
                    let scale = min(1, 4096 / max(originalSize.width, originalSize.height))
                    proxySize = evenSize(CGSize(width: originalSize.width * scale, height: originalSize.height * scale))
                }
                let prefix = item.crop == nil ? "still" : "still-crop"
                let proxy = ProjectStore.audioURL(for: project, filename: "\(prefix)-\(item.id.uuidString).mov")
                try await ensureStillProxy(imageURL: url, destination: proxy, canvas: proxySize)
                asset = AVURLAsset(url: proxy)
            } else { asset = AVURLAsset(url: url) }
            guard let sourceTrack = try await asset.loadTracks(withMediaType: .video).first else { throw MainTrackError.invalidMedia(item.filename) }
            let transform = try await sourceTrack.load(.preferredTransform)
            let size = try await sourceTrack.load(.naturalSize)
            if index == 0 && item.kind == .video {
                let displayed = CGRect(origin: .zero, size: size).applying(transform).standardized.size
                guard displayed.width > 0 && displayed.height > 0 else { throw MainTrackError.invalidMedia(item.filename) }
                canvas = evenSize(displayed)
            }
            let sourceRange: CMTimeRange
            if item.kind == .image {
                sourceRange = CMTimeRange(start: .zero, duration: CMTime(value: 1, timescale: 30))
            } else {
                let assetDuration = try await asset.load(.duration).seconds
                guard item.sourceIn >= 0, item.sourceOut > item.sourceIn,
                      item.sourceOut <= assetDuration + 0.05 else { throw MainTrackError.invalidMedia(item.filename) }
                sourceRange = CMTimeRange(start: CMTime(seconds: item.sourceIn, preferredTimescale: 600),
                                          duration: CMTime(seconds: item.sourceOut - item.sourceIn, preferredTimescale: 600))
            }
            let startTime = CMTime(seconds: cursor, preferredTimescale: 600)
            try videoTrack.insertTimeRange(sourceRange, of: sourceTrack, at: startTime)
            if item.kind == .video, !item.muted {
                for audio in try await asset.loadTracks(withMediaType: .audio) {
                    guard let destination = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { continue }
                    try destination.insertTimeRange(sourceRange, of: audio, at: startTime)
                    audioInfo.append((destination, cursor, cursor + item.timelineDuration,
                                      item.sourceVolume, item.fadeIn / max(0.1, item.speed), item.fadeOut / max(0.1, item.speed)))
                }
            }
            let target = CMTime(seconds: item.timelineDuration, preferredTimescale: 600)
            if abs(target.seconds - sourceRange.duration.seconds) > 0.001 {
                composition.scaleTimeRange(CMTimeRange(start: startTime, duration: sourceRange.duration), toDuration: target)
            }
            cursor += item.timelineDuration
            segmentInfo.append((cursor, transform, item.kind == .image))
        }
        let total = cursor
        for layer in project.audioLayers where !layer.muted && layer.duration > 0.01 && layer.start < total {
            try Task.checkCancellation()
            let url = ProjectStore.audioURL(for: project, filename: layer.filename)
            guard FileManager.default.fileExists(atPath: url.path) else { throw AudioEngineError.missingAudio(layer.name) }
            let source = AVURLAsset(url: url)
            guard let sourceTrack = try await source.loadTracks(withMediaType: .audio).first else { throw AudioEngineError.missingAudio(layer.name) }
            let sourceDuration = try await source.load(.duration).seconds
            guard sourceDuration.isFinite && sourceDuration > layer.sourceOffset + 0.01 else { throw AudioEngineError.missingAudio(layer.name) }
            guard let destination = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { continue }
            var remaining = min(layer.duration, total - layer.start)
            var position = layer.start
            var offset = layer.sourceOffset
            while remaining > 0.01 {
                try Task.checkCancellation()
                let length = min(remaining, sourceDuration - offset)
                try destination.insertTimeRange(CMTimeRange(start: CMTime(seconds: offset, preferredTimescale: 600),
                                                            duration: CMTime(seconds: length, preferredTimescale: 600)),
                                                of: sourceTrack, at: CMTime(seconds: position, preferredTimescale: 600))
                remaining -= length; position += length; offset = 0
                if !layer.loop { break }
            }
            audioInfo.append((destination, layer.start, position, layer.volume, layer.fadeIn, layer.fadeOut))
        }
        let headroom = min(1, 0.9 / max(0.9, audioInfo.reduce(0) { $0 + $1.volume }))
        let audioMix = AVMutableAudioMix()
        audioMix.inputParameters = audioInfo.map { info in
            let parameters = AVMutableAudioMixInputParameters(track: info.track)
            parameters.audioTimePitchAlgorithm = .spectral
            let gain = Float(info.volume * headroom)
            parameters.setVolume(gain, at: CMTime(seconds: info.start, preferredTimescale: 600))
            let fadeIn = min(info.fadeIn, (info.end - info.start) / 2)
            let fadeOut = min(info.fadeOut, (info.end - info.start) / 2)
            if fadeIn > 0 {
                parameters.setVolumeRamp(fromStartVolume: 0, toEndVolume: gain,
                                         timeRange: CMTimeRange(start: CMTime(seconds: info.start, preferredTimescale: 600),
                                                                duration: CMTime(seconds: fadeIn, preferredTimescale: 600)))
            }
            if fadeOut > 0 {
                parameters.setVolumeRamp(fromStartVolume: gain, toEndVolume: 0,
                                         timeRange: CMTimeRange(start: CMTime(seconds: info.end - fadeOut, preferredTimescale: 600),
                                                                duration: CMTime(seconds: fadeOut, preferredTimescale: 600)))
            }
            return parameters
        }
        try Task.checkCancellation()
        let overlays = project.imageOverlays.isEmpty ? nil : ImageOverlayRenderer(project: project)
        let stickers = project.stickerLayers.isEmpty ? nil : StickerRenderer(project: project)
        let texts = project.textLayers.isEmpty ? nil : TextRenderer(layers: project.textLayers)
        let baseCanvas = canvas
        let segments = segmentInfo
        let grades = items.map { item in
            var grade = project
            grade.filter = item.filterOverride ?? project.filter
            grade.intensity = item.intensityOverride ?? project.intensity
            grade.adjustments = item.adjustmentsOverride ?? project.adjustments
            return grade
        }
        let handler: @Sendable (AVAsynchronousCIImageFilteringRequest) -> Void = { request in
            let time = request.compositionTime.seconds
            guard let index = segments.firstIndex(where: { time < $0.end + 0.0001 }) else {
                request.finish(with: NSError(domain: AVFoundationErrorDomain, code: -1)); return
            }
            let info = segments[index]
            var frame = request.sourceImage
            // The CI request uses Core Image's bottom-left coordinate system; composition
            // track metadata is expressed in AVFoundation display coordinates. Inverting the
            // source display transform maps the decoded pixels to our upright canvas.
            if !info.isProxy { frame = frame.transformed(by: info.transform.inverted()) }
            frame = frame.transformed(by: CGAffineTransform(translationX: -frame.extent.minX, y: -frame.extent.minY))
            if let crop = items[index].crop {
                frame = ClipCropRenderer.apply(frame, crop: crop, degrees: items[index].rotationDegrees)
            }
            let angle = items[index].crop == nil ? CGFloat(items[index].rotationDegrees * .pi / 180) : 0
            if angle != 0 {
                let center = CGPoint(x: frame.extent.midX, y: frame.extent.midY)
                frame = frame.transformed(by: CGAffineTransform(translationX: -center.x, y: -center.y))
                    .transformed(by: CGAffineTransform(rotationAngle: angle))
                    .transformed(by: CGAffineTransform(translationX: center.x, y: center.y))
            }
            let factor = min(baseCanvas.width / max(1, frame.extent.width), baseCanvas.height / max(1, frame.extent.height))
            let fitted = frame.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
                .transformed(by: CGAffineTransform(translationX: (baseCanvas.width - frame.extent.width * factor) / 2,
                                                   y: (baseCanvas.height - frame.extent.height * factor) / 2))
            let black = CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: baseCanvas))
            let graded = FilterEngine.apply(fitted, project: grades[index], before: before).composited(over: black)
            let withImages = overlays?.draw(over: graded, at: time) ?? graded
            let withStickers = stickers?.draw(over: withImages, at: time) ?? withImages
            var output = texts?.draw(over: withStickers, at: time) ?? withStickers
            if let outputShortSide {
                let scale = CGFloat(outputShortSide) / min(baseCanvas.width, baseCanvas.height)
                output = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            }
            request.finish(with: output, context: nil)
        }
        let videoComposition: AVMutableVideoComposition = try await withCheckedThrowingContinuation { continuation in
            AVMutableVideoComposition.videoComposition(with: composition, applyingCIFiltersWithHandler: handler) { result, error in
                if let result { continuation.resume(returning: result) }
                else { continuation.resume(throwing: error ?? MainTrackError.cannotCreateTrack) }
            }
        }
        let scale = CGFloat(outputShortSide ?? Int(min(canvas.width, canvas.height))) / min(canvas.width, canvas.height)
        videoComposition.renderSize = evenSize(CGSize(width: canvas.width * scale, height: canvas.height * scale))
        videoComposition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
        videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(fps ?? 30))
        videoComposition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        videoComposition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        videoComposition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        return MainTrackBuild(composition: composition, audioMix: audioMix,
                              videoComposition: videoComposition, canvasSize: canvas)
    }

    nonisolated private static func evenSize(_ size: CGSize) -> CGSize {
        CGSize(width: CGFloat(max(2, Int(size.width / 2) * 2)), height: CGFloat(max(2, Int(size.height / 2) * 2)))
    }

    nonisolated private static func imageSize(url: URL) throws -> CGSize {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { throw MainTrackError.invalidMedia(url.lastPathComponent) }
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        return evenSize([5, 6, 7, 8].contains(orientation) ? CGSize(width: height, height: width) : CGSize(width: width, height: height))
    }

    nonisolated private static func writeStillProxy(imageURL: URL, destination: URL, canvas: CGSize) async throws {
        guard let source = CGImageSourceCreateWithURL(imageURL as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: max(canvas.width, canvas.height)
              ] as CFDictionary) else { throw MainTrackError.invalidMedia(imageURL.lastPathComponent) }
        let writer = try AVAssetWriter(outputURL: destination, fileType: .mov)
        defer {
            if writer.status != .completed { try? FileManager.default.removeItem(at: destination) }
        }
        let settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.h264,
                                      AVVideoWidthKey: Int(canvas.width), AVVideoHeightKey: Int(canvas.height)]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let attributes: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                                          kCVPixelBufferWidthKey as String: Int(canvas.width),
                                          kCVPixelBufferHeightKey as String: Int(canvas.height)]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attributes)
        guard writer.canAdd(input) else { throw MainTrackError.cannotCreateTrack }
        writer.add(input)
        let image = CIImage(cgImage: cgImage)
        let factor = min(canvas.width / CGFloat(cgImage.width), canvas.height / CGFloat(cgImage.height))
        let scaled = image.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
            .transformed(by: CGAffineTransform(translationX: (canvas.width - CGFloat(cgImage.width) * factor) / 2,
                                               y: (canvas.height - CGFloat(cgImage.height) * factor) / 2))
        let frame = scaled.composited(over: CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: canvas)))
        let context = CIContext(options: [.cacheIntermediates: false])
        guard writer.startWriting() else { throw writer.error ?? MainTrackError.cannotCreateTrack }
        writer.startSession(atSourceTime: .zero)
        guard let pool = adaptor.pixelBufferPool else { throw MainTrackError.cannotCreateTrack }
        var buffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &buffer) == kCVReturnSuccess,
              let buffer else { throw MainTrackError.cannotCreateTrack }
        context.render(frame, to: buffer)
        while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(10)) }
        guard adaptor.append(buffer, withPresentationTime: .zero) else { throw writer.error ?? MainTrackError.cannotCreateTrack }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? MainTrackError.cannotCreateTrack }
    }
}
