import AVFoundation
import CoreVideo
import Foundation

/// Synthetic frames begin at 0, 0.5, 1.4, 1.6 and 2.5 seconds.
@main struct GenerateVFRFixture {
    static func main() async throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        guard !FileManager.default.fileExists(atPath: url.path) else { fatalError("Output already exists") }
        let dimension = CommandLine.arguments.count > 3 ? (Int(CommandLine.arguments[3]) ?? 64) : 64
        guard dimension >= 64 && dimension <= 2048 && dimension.isMultiple(of: 2) else { fatalError("Invalid dimension") }
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: dimension, AVVideoHeightKey: dimension
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: dimension, kCVPixelBufferHeightKey as String: dimension
        ])
        guard writer.canAdd(input) else { fatalError("Cannot add writer input") }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error! }
        writer.startSession(atSourceTime: .zero)
        let frameTimes: [CMTime]
        if CommandLine.arguments.count > 2, let fps = Int32(CommandLine.arguments[2]), fps > 0, fps <= 60 {
            frameTimes = (0..<(fps * 3)).map { CMTime(value: Int64($0), timescale: fps) }
        } else {
            frameTimes = [0.0, 0.5, 1.4, 1.6, 2.5].map { CMTime(seconds: $0, preferredTimescale: 600) }
        }
        for (index, time) in frameTimes.enumerated() {
            var buffer: CVPixelBuffer?
            guard CVPixelBufferCreate(nil, dimension, dimension, kCVPixelFormatType_32BGRA, nil, &buffer) == kCVReturnSuccess,
                  let buffer else { fatalError("Cannot allocate frame") }
            CVPixelBufferLockBaseAddress(buffer, [])
            memset(CVPixelBufferGetBaseAddress(buffer)!, Int32(index * 35), CVPixelBufferGetDataSize(buffer))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(1)) }
            guard adaptor.append(buffer, withPresentationTime: time) else { throw writer.error! }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(seconds: 3, preferredTimescale: 600))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error! }
        print("PASS generated synthetic VFR fixture")
    }
}
