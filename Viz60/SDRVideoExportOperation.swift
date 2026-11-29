import AVFoundation
import Foundation

/// The canned H.264 export preset limits large frames to 30 fps. Configure the
/// encoder directly for SDR 2K/4K60, retaining the same composition and audio mix.
@MainActor final class SDRVideoExportOperation: ExportOperation {
    private let asset: AVAsset
    private let composition: AVVideoComposition
    private let audioMix: AVAudioMix?
    private let fps: Int
    private let progress: @MainActor (Double) -> Void
    private var worker: SDRExportWorker?

    init(asset: AVAsset, composition: AVVideoComposition, audioMix: AVAudioMix?, fps: Int,
         progress: @escaping @MainActor (Double) -> Void) {
        self.asset = asset; self.composition = composition; self.audioMix = audioMix
        self.fps = fps; self.progress = progress
    }
    func run(to url: URL) async throws {
        try Task.checkCancellation()
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        let duration = try await asset.load(.duration).seconds
        let progress = self.progress
        let job = try SDRExportWorker(asset: asset, video: video, audio: audio, composition: composition,
            audioMix: audioMix, fps: fps, duration: duration, destination: url) { value in
                Task { @MainActor in progress(value) }
            }
        worker = job
        defer { worker = nil }
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            try await withCheckedThrowingContinuation { job.start($0) }
        } onCancel: { job.cancel() }
        progress(1)
    }
    func cancel() { worker?.cancel() }
}

private final class SDRExportWorker: @unchecked Sendable {
    private final class Stream {
        let input: AVAssetWriterInput
        let output: AVAssetReaderOutput
        let queue: DispatchQueue
        let video: Bool
        var ended = false
        var lastProgress = 0.0
        var currentFrame: CMSampleBuffer?
        var nextFrame: CMSampleBuffer?
        var frameIndex: Int64 = 0
        var loadedFirstFrame = false
        init(input: AVAssetWriterInput, output: AVAssetReaderOutput, video: Bool) {
            self.input = input; self.output = output; self.video = video
            queue = DispatchQueue(label: "studio.viz.export.\(video ? "video" : "audio")", qos: .userInitiated)
        }
    }
    private let reader: AVAssetReader
    private let writer: AVAssetWriter
    private var streams: [Stream] = []
    private let duration: Double
    private let fps: Int
    private let progress: @Sendable (Double) -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Error>?
    private var result: Result<Void, Error>?
    private var remaining = 0

    init(asset: AVAsset, video: [AVAssetTrack], audio: [AVAssetTrack], composition: AVVideoComposition,
         audioMix: AVAudioMix?, fps: Int, duration: Double, destination: URL,
         progress: @escaping @Sendable (Double) -> Void) throws {
        self.duration = duration; self.progress = progress; self.fps = fps
        reader = try AVAssetReader(asset: asset)
        writer = try AVAssetWriter(outputURL: destination, fileType: .mp4)
        writer.movieTimeScale = 60000
        let size = composition.renderSize
        let videoOutput = AVAssetReaderVideoCompositionOutput(videoTracks: video,
            videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        videoOutput.videoComposition = composition
        videoOutput.alwaysCopiesSampleData = false
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoExpectedSourceFrameRateKey: fps,
                AVVideoAverageBitRateKey: Int(min(60_000_000, max(8_000_000, size.width * size.height * Double(fps) * 0.09))),
                AVVideoMaxKeyFrameIntervalKey: fps * 2,
                AVVideoAllowFrameReorderingKey: false
            ]
        ])
        guard reader.canAdd(videoOutput), writer.canAdd(videoInput) else { throw CocoaError(.fileWriteUnknown) }
        reader.add(videoOutput); writer.add(videoInput)
        streams.append(Stream(input: videoInput, output: videoOutput, video: true))
        if !audio.isEmpty {
            let output = AVAssetReaderAudioMixOutput(audioTracks: audio, audioSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000,
                AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ])
            output.audioMix = audioMix; output.audioTimePitchAlgorithm = .timeDomain
            output.alwaysCopiesSampleData = false
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000,
                AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192000
            ])
            guard reader.canAdd(output), writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
            reader.add(output); writer.add(input)
            streams.append(Stream(input: input, output: output, video: false))
        }
        streams.forEach { $0.input.expectsMediaDataInRealTime = false }
        remaining = streams.count
    }

    func start(_ continuation: CheckedContinuation<Void, Error>) {
        lock.lock()
        if let result { lock.unlock(); continuation.resume(with: result); return }
        self.continuation = continuation
        lock.unlock()
        guard writer.startWriting(), reader.startReading() else { finish(.failure(writer.error ?? reader.error ?? CocoaError(.fileWriteUnknown))); return }
        writer.startSession(atSourceTime: .zero)
        for stream in streams {
            stream.input.requestMediaDataWhenReady(on: stream.queue) { [weak self, weak stream] in
                guard let self, let stream else { return }
                self.drain(stream)
            }
        }
    }
    private var finished: Bool { lock.lock(); defer { lock.unlock() }; return result != nil }
    private func drain(_ stream: Stream) {
        guard !stream.ended, !finished else { return }
        while stream.input.isReadyForMoreMediaData && !finished {
            let sample: CMSampleBuffer?
            do { sample = stream.video ? try videoSample(stream) : stream.output.copyNextSampleBuffer() }
            catch { finish(.failure(error)); return }
            guard let sample else {
                if reader.status == .failed { finish(.failure(reader.error ?? CocoaError(.fileReadUnknown))); return }
                stream.ended = true; stream.input.markAsFinished()
                lock.lock(); remaining -= 1; let last = remaining == 0; lock.unlock()
                if last {
                    writer.finishWriting { [weak self] in
                        guard let self else { return }
                        self.finish(self.writer.status == .completed ? .success(()) : .failure(self.writer.error ?? CocoaError(.fileWriteUnknown)))
                    }
                }
                return
            }
            guard stream.input.append(sample) else { finish(.failure(writer.error ?? CocoaError(.fileWriteUnknown))); return }
            if stream.video {
                let fraction = min(0.99, max(0, CMSampleBufferGetPresentationTimeStamp(sample).seconds / max(duration, 0.001)))
                if fraction - stream.lastProgress >= 0.01 { stream.lastProgress = fraction; progress(fraction) }
            }
        }
    }
    /// Reader output may retain the source's variable cadence. Hold decoded
    /// frames on an explicit output clock; never encode gaps or rely on an
    /// encoder's "expected FPS" hint to duplicate frames.
    private func videoSample(_ stream: Stream) throws -> CMSampleBuffer? {
        let time = CMTime(value: stream.frameIndex, timescale: Int32(fps))
        guard time.seconds < duration else { return nil }
        func readFrame() -> CMSampleBuffer? {
            while !finished, let sample = stream.output.copyNextSampleBuffer() {
                if CMSampleBufferGetImageBuffer(sample) != nil,
                   CMSampleBufferGetPresentationTimeStamp(sample).isNumeric { return sample }
            }
            return nil
        }
        if !stream.loadedFirstFrame {
            stream.loadedFirstFrame = true
            stream.currentFrame = readFrame(); stream.nextFrame = readFrame()
        }
        while let next = stream.nextFrame, CMTimeCompare(CMSampleBufferGetPresentationTimeStamp(next), time) <= 0 {
            stream.currentFrame = next; stream.nextFrame = readFrame()
        }
        guard let frame = stream.currentFrame else { return nil }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: Int32(fps)),
            presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var retimed: CMSampleBuffer?
        guard CMSampleBufferCreateCopyWithNewTiming(allocator: kCFAllocatorDefault, sampleBuffer: frame,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleBufferOut: &retimed) == noErr else { throw CocoaError(.fileReadCorruptFile) }
        stream.frameIndex += 1
        return retimed
    }
    func cancel() { finish(.failure(CancellationError())) }
    private func finish(_ value: Result<Void, Error>) {
        lock.lock()
        guard result == nil else { lock.unlock(); return }
        result = value; let pending = continuation; continuation = nil
        lock.unlock()
        if case .failure = value { reader.cancelReading(); writer.cancelWriting() }
        pending?.resume(with: value)
    }
}
