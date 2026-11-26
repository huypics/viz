import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation

/// Paused preview frames come from the same asset and video composition as the
/// player. Submission to SwiftUI is not an acknowledgement of screen display.
@MainActor final class TimelineStillPreview: ObservableObject {
    enum State: Equatable { case idle, pending, submitted, failed }
    @Published private(set) var image: CGImage?
    @Published private(set) var state: State = .idle
    @Published private(set) var submittedTime: Double?
    @Published private(set) var submittedClip: UUID?
#if DEBUG
    @Published private(set) var inFlightSupersessions = 0
    private var decodingGeneration: UInt64?
#endif
    private var generation: UInt64 = 0
    private var generator: AVAssetImageGenerator?
    private weak var generatorItem: AVPlayerItem?
    private var generatorComposition: AVVideoComposition?
    private var worker: Task<Void, Never>?
    private var deadline: Task<Void, Never>?

    func reset() {
        generation &+= 1
        worker?.cancel(); worker = nil
        deadline?.cancel(); deadline = nil
        generator?.cancelAllCGImageGeneration(); generator = nil
        generatorItem = nil; generatorComposition = nil
        image = nil; submittedTime = nil; submittedClip = nil; state = .idle
    }

    func request(item: AVPlayerItem, time: CMTime, segment: CMTimeRange, clip: UUID,
                 sourceURL: URL, sourceStart: CMTime, isStill: Bool,
                 speed: Double = 1, sourceDuration: CMTime? = nil) {
        guard speed.isFinite, (0.1...10).contains(speed), time.isNumeric, segment.isValid, segment.containsTime(time) else { reset(); state = .failed; return }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-Viz60PreviewTrace"),
           state == .pending, decodingGeneration == generation { inFlightSupersessions += 1 }
#endif
        generation &+= 1
        let requestGeneration = generation
        worker?.cancel()
        deadline?.cancel()
        generator?.cancelAllCGImageGeneration()
        let next: AVAssetImageGenerator
        if generatorItem === item, generatorComposition === item.videoComposition, let existing = generator {
            next = existing
        } else {
            next = AVAssetImageGenerator(asset: item.asset)
            // Paused preview is displayed in the phone editor viewport; asking
            // AVFoundation for an unrestricted 4K still stalls first open on
            // large source movies without improving the on-screen result.
            next.maximumSize = CGSize(width: 2048, height: 2048)
            next.videoComposition = item.videoComposition
            next.appliesPreferredTrackTransform = item.videoComposition == nil
            next.requestedTimeToleranceBefore = .zero
            next.requestedTimeToleranceAfter = .zero
            generator = next; generatorItem = item; generatorComposition = item.videoComposition
        }
        state = .pending
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            guard let self, self.generation == requestGeneration, self.state == .pending else { return }
            self.worker?.cancel(); next.cancelAllCGImageGeneration(); self.state = .failed
        }
        worker = Task { [weak self, weak item] in
            do {
#if DEBUG
                self?.decodingGeneration = requestGeneration
#endif
                let result = try await next.image(at: time)
#if DEBUG
                if self?.decodingGeneration == requestGeneration { self?.decodingGeneration = nil }
#endif
                guard let self, let item, !Task.isCancelled, self.generation == requestGeneration,
                      self.generator === next, self.generatorItem === item,
                      item.videoComposition === self.generatorComposition else { return }
                guard result.actualTime.isNumeric, segment.containsTime(result.actualTime),
                      CMTimeCompare(result.actualTime, time) <= 0 else {
                    self.deadline?.cancel(); self.state = .failed; return
                }
                if !isStill && CMTimeCompare(result.actualTime, time) != 0 {
                    let candidate = CMTimeAdd(sourceStart, CMTimeMultiplyByFloat64(CMTimeSubtract(result.actualTime, segment.start), multiplier: speed))
                    let target = CMTimeAdd(sourceStart, CMTimeMultiplyByFloat64(CMTimeSubtract(time, segment.start), multiplier: speed))
                    let sourceEnd = CMTimeAdd(sourceStart, sourceDuration ?? CMTimeMultiplyByFloat64(segment.duration, multiplier: speed))
                    guard try await TimelineSampleInterval.contains(url: sourceURL, candidate: candidate,
                                                                    target: target, sourceEnd: sourceEnd) else {
                        guard !Task.isCancelled, self.generation == requestGeneration else { return }
                        self.deadline?.cancel(); self.state = .failed; return
                    }
                }
                guard !Task.isCancelled, self.generation == requestGeneration, self.generator === next,
                      self.generatorItem === item, item.videoComposition === self.generatorComposition else { return }
                self.image = result.image
                self.submittedTime = result.actualTime.seconds
                self.submittedClip = clip
                self.deadline?.cancel()
                self.state = .submitted
            } catch {
#if DEBUG
                if self?.decodingGeneration == requestGeneration { self?.decodingGeneration = nil }
#endif
                guard let self, !Task.isCancelled, self.generation == requestGeneration else { return }
                self.deadline?.cancel(); self.state = .failed
            }
        }
    }
}
