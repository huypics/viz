import Foundation
import AVFoundation
import CoreMedia
import Combine

@MainActor
final class SliceEditor: ObservableObject {
    let player = AVPlayer()
    @Published private(set) var duration = CMTime.zero
    @Published private(set) var aspectRatio: CGFloat = 9 / 16
    @Published var error: String?
    @Published private(set) var output: URL?
    @Published private(set) var exporting = false
    private var source: URL?
    private let scale: CMTimeScale = 60000
    @Published var startSeconds = 0.0 {
        didSet {
            guard duration.seconds > 0 else { return }
            if startSeconds > endSeconds - 0.1 { startSeconds = max(0, endSeconds - 0.1) }
            player.seek(to: start, toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }
    @Published var endSeconds = 0.0 {
        didSet {
            guard duration.seconds > 0 else { return }
            if endSeconds < startSeconds + 0.1 { endSeconds = min(duration.seconds, startSeconds + 0.1) }
            player.seek(to: CMTimeMaximum(start, CMTimeSubtract(end, CMTime(value: 1, timescale: 30))), toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }
    var start: CMTime { CMTime(seconds: startSeconds, preferredTimescale: scale) }
    var end: CMTime { CMTime(seconds: endSeconds, preferredTimescale: scale) }

    func importVideo(_ result: Result<URL, Error>) async {
        do {
            let url = try result.get()
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Viz60Imports", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let copy = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension)
            try await Task.detached { try FileManager.default.copyItem(at: url, to: copy) }.value
            let asset = AVURLAsset(url: copy)
            let length = try await asset.load(.duration)
            guard length.isNumeric, length.seconds >= 0.1, let track = try await asset.loadTracks(withMediaType: .video).first else {
                try? FileManager.default.removeItem(at: copy)
                throw ImportError.unsupported
            }
            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let oriented = CGRect(origin: .zero, size: size).applying(transform).standardized.size
            let previous = source
            source = copy; output = nil; duration = .zero
            startSeconds = 0; endSeconds = length.seconds; duration = length
            aspectRatio = abs(oriented.width / max(oriented.height, 1))
            player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
            if let previous { try? FileManager.default.removeItem(at: previous) }
        } catch { self.error = error.localizedDescription }
    }

    func export() async {
        guard let source, CMTimeCompare(end, start) > 0 else { return }
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            error = "This video cannot be exported on this device."; return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Viz60-\(UUID().uuidString).mp4")
        session.timeRange = CMTimeRange(start: start, end: end)
        exporting = true
        defer { exporting = false }
        do {
            try await session.export(to: url, as: .mp4)
            output = url
        } catch {
            try? FileManager.default.removeItem(at: url)
            self.error = error.localizedDescription
        }
    }
    enum ImportError: LocalizedError {
        case unsupported
        var errorDescription: String? { "Choose a readable video at least 0.1 seconds long." }
    }
}
