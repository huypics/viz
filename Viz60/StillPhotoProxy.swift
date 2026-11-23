import Foundation
import AVFoundation
import CoreGraphics
import ImageIO
import CoreVideo

/// A compact source for a static photo. The original image remains the source of
/// truth; the proxy is app-owned derived media, not a substitute for the image.
enum StillPhotoProxy {
    private final class Completion: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Void, Error>?
        private var result: Result<Void, Error>?
        private var cancelled = false
        var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
        func markCancelled() { lock.lock(); cancelled = true; lock.unlock() }
        func install(_ value: CheckedContinuation<Void, Error>) {
            lock.lock()
            if let result { lock.unlock(); value.resume(with: result); return }
            continuation = value; lock.unlock()
        }
        func finish(_ value: Result<Void, Error>) {
            lock.lock()
            guard result == nil else { lock.unlock(); return }
            result = value; let pending = continuation; continuation = nil
            lock.unlock(); pending?.resume(with: value)
        }
    }
    enum Failure: LocalizedError {
        case invalidImage, animatedImage, unsupportedColor, cannotWrite
        var errorDescription: String? {
            switch self {
            case .invalidImage: return "This image could not be decoded."
            case .animatedImage: return "Animated images are not supported as photo clips yet."
            case .unsupportedColor: return "Wide-gamut or HDR images are not supported yet. Choose an SDR image."
            case .cannotWrite: return "The image clip could not be prepared."
            }
        }
    }
    static func create(image url: URL, destination: URL) async throws -> MediaColorMode {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 else { throw Failure.invalidImage }
        guard CGImageSourceGetCount(source) == 1 else { throw Failure.animatedImage }
        let sourceProperties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let hasGainMap = CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kCGImageAuxiliaryDataTypeHDRGainMap) != nil ||
            CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kCGImageAuxiliaryDataTypeISOGainMap) != nil
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                         kCGImageSourceCreateThumbnailWithTransform: true,
                                         kCGImageSourceThumbnailMaxPixelSize: 4096,
                                         kCGImageSourceDecodeToHDR: false]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary), image.width > 0, image.height > 0 else { throw Failure.invalidImage }
        let sourceSpaceName = (sourceProperties?[kCGImagePropertyProfileName] as? String ?? "") +
            (image.colorSpace?.name as String? ?? "")
        let mode: MediaColorMode = hasGainMap ? .hdr :
            ((sourceSpaceName.localizedCaseInsensitiveContains("p3") || sourceSpaceName.localizedCaseInsensitiveContains("2020") ||
              sourceSpaceName.localizedCaseInsensitiveContains("wide") || sourceSpaceName.localizedCaseInsensitiveContains("extended")) ? .wideColor : .sdr)
        let width = max(2, ((image.width + 1) / 2) * 2), height = max(2, ((image.height + 1) / 2) * 2)
        var frame: CVPixelBuffer?
        let attrs: [CFString: Any] = [kCVPixelBufferIOSurfacePropertiesKey: [:], kCVPixelBufferMetalCompatibilityKey: true]
        guard CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &frame) == kCVReturnSuccess, let frame else { throw Failure.cannotWrite }
        CVPixelBufferLockBaseAddress(frame, [])
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(frame), width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(frame), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue) else {
            CVPixelBufferUnlockBaseAddress(frame, []); throw Failure.cannotWrite
        }
        context.setFillColor(CGColor(gray: 0, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (width - image.width) / 2, y: (height - image.height) / 2, width: image.width, height: image.height))
        CVPixelBufferUnlockBaseAddress(frame, [])
        // The CGContext writes sRGB-encoded RGB. Tell the encoder the input
        // transfer function so it can convert correctly to the Rec. 709 proxy.
        CVBufferSetAttachment(frame, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
        CVBufferSetAttachment(frame, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_sRGB, .shouldPropagate)
        CVBufferSetAttachment(frame, kCVImageBufferCGColorSpaceKey, CGColorSpace(name: CGColorSpace.sRGB)!, .shouldPropagate)
        try Task.checkCancellation()
        let writer = try AVAssetWriter(outputURL: destination, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: max(2_000_000, width * height * 15)]])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        guard writer.canAdd(input) else { throw Failure.cannotWrite }
        writer.add(input); guard writer.startWriting() else { throw writer.error ?? Failure.cannotWrite }; writer.startSession(atSourceTime: .zero)
        // Write a full 30 fps source: sparse samples can leave blank frames at
        // composition boundaries. The decoded immutable image is reused.
        let queue = DispatchQueue(label: "viz60.still.proxy")
        let completion = Completion()
        do {
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    completion.install(continuation)
                    var index = 0
                    var finished = false
                    input.requestMediaDataWhenReady(on: queue) {
                        guard !finished else { return }
                        while input.isReadyForMoreMediaData {
                            if completion.isCancelled {
                                finished = true; writer.cancelWriting(); completion.finish(.failure(CancellationError())); return
                            }
                            if index < 90 {
                                let time = CMTime(value: Int64(index), timescale: 30)
                                guard adaptor.append(frame, withPresentationTime: time) else {
                                    finished = true; completion.finish(.failure(writer.error ?? Failure.cannotWrite)); return
                                }
                                index += 1
                            } else {
                                finished = true; input.markAsFinished(); writer.endSession(atSourceTime: CMTime(seconds: 3, preferredTimescale: 600))
                                writer.finishWriting { if let error = writer.error { completion.finish(.failure(error)) } else { completion.finish(.success(())) } }
                                return
                            }
                        }
                    }
                }
            } onCancel: {
                completion.markCancelled()
                queue.async { writer.cancelWriting(); completion.finish(.failure(CancellationError())) }
            }
            try Task.checkCancellation()
            return mode
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }
}
