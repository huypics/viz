import AVFoundation
import CryptoKit
import Foundation

@main struct OriginalVideoExportIntegration {
    static func samples(_ asset: AVAsset, type: AVMediaType) async throws -> [Data] {
        guard let track = try await asset.loadTracks(withMediaType: type).first else { return [] }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        guard reader.startReading() else { throw reader.error! }
        var hashes: [Data] = []
        while let sample = output.copyNextSampleBuffer() {
            guard CMSampleBufferGetNumSamples(sample) > 0 else { continue }
            guard let block = CMSampleBufferGetDataBuffer(sample) else { fatalError("No sample data") }
            var bytes = Data(count: CMBlockBufferGetDataLength(block))
            let status = bytes.withUnsafeMutableBytes {
                CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: $0.count, destination: $0.baseAddress!)
            }
            guard status == noErr else { fatalError("Cannot read sample") }
            hashes.append(Data(SHA256.hash(data: bytes)))
        }
        guard reader.status == .completed else { throw reader.error! }
        return hashes
    }

    @MainActor static func main() async throws {
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let vfr = URL(fileURLWithPath: CommandLine.arguments[2])
        let directory = URL(fileURLWithPath: CommandLine.arguments[3], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let asset = AVURLAsset(url: source)
        let duration = try await asset.load(.duration)
        let track = try await asset.loadTracks(withMediaType: .video)[0]
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
        let canvas = bounds.size
        var project = TimelineProject()
        project.clips = [ProjectClip(id: UUID(), filename: source.lastPathComponent, start: ProjectTime(.zero), duration: ProjectTime(duration))]
        guard OriginalVideoExport.source(project: project, directory: source.deletingLastPathComponent()) == source else { fatalError("Original rejected") }
        for edit in 0..<8 {
            var changed = project
            switch edit {
            case 0: changed.clips[0].speed = 2
            case 1: changed.clips[0].start = ProjectTime(CMTime(value: 1, timescale: 30))
            case 2: changed.clips[0].framing = ClipFraming(zoom: 1.5)
            case 3: changed.clips[0].filterName = "Saigon Chrome"
            case 4: changed.clips[0].adjustments = ClipAdjustments(enabled: true, brightness: 0.1)
            case 5: changed.clips[0].transitionDuration = 0.35
            case 6: changed.clips[0].sourceAudioMix = AudioClipMix(volume: 0.5)
            default: changed.clips.append(changed.clips[0])
            }
            guard OriginalVideoExport.source(project: changed, directory: directory) == nil else { fatalError("Edit \(edit) bypassed rendering") }
        }
        guard try await OriginalVideoExport.canCopy(source: source, duration: duration, canvas: canvas, fps: 60) == false,
              try await OriginalVideoExport.canCopy(source: source, duration: duration, canvas: CGSize(width: canvas.width * 2, height: canvas.height * 2), fps: 30) == false,
              try await OriginalVideoExport.canCopy(source: source, duration: CMTime(seconds: 2, preferredTimescale: 600), canvas: canvas, fps: 30) == false else { fatalError("Conversion/trim bypassed rendering") }
        let vfrAsset = AVURLAsset(url: vfr)
        guard try await OriginalVideoExport.canCopy(source: vfr, duration: vfrAsset.load(.duration), canvas: CGSize(width: 64, height: 64), fps: 30) == false else { fatalError("VFR bypassed conversion") }
        do {
            let start = Date()
            guard try await OriginalVideoExport.canCopy(source: source, duration: duration, canvas: canvas, fps: 30) else { fatalError("No fast export") }
            let output = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
            let lifecycle = ExportLifecycle()
            guard await lifecycle.run(operation: OriginalCopyExportOperation(source: source), destination: output) else { fatalError("Export failed: \(lifecycle.state)") }
            let elapsed = Date().timeIntervalSince(start)
            let exported = AVURLAsset(url: output)
            let exportedDuration = try await exported.load(.duration)
            guard abs(exportedDuration.seconds - duration.seconds) < 0.001 else { fatalError("Timing changed") }
            for media: AVMediaType in [.video, .audio] {
                let before = try await samples(asset, type: media)
                let after = try await samples(exported, type: media)
                guard before == after else { fatalError("\(media.rawValue) encoded samples changed") }
            }
            let frame = try await AVAssetImageGenerator(asset: exported).image(at: CMTime(seconds: 1, preferredTimescale: 600))
            guard frame.image.width > 0 else { fatalError("Cannot decode output") }
            print("PASS original copy elapsed=\(elapsed)s duration=\(exportedDuration.seconds)s identical video/audio packets; edits, trim, FPS, resize and VFR rejected")
        }
        // Regression: the lifecycle must honor the requested container.
        for type: AVFileType in [.mp4, .mov] {
            let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough)!
            let output = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(type == .mov ? "mov" : "mp4")
            let lifecycle = ExportLifecycle()
            guard await lifecycle.run(operation: AVExportOperation(session: session, fileType: type), destination: output) else { fatalError("Container export failed") }
            let header = try Data(contentsOf: output).prefix(32)
            guard header.range(of: Data((type == .mov ? "qt  " : "mp42").utf8)) != nil else { fatalError("Wrong container") }
            print("PASS requested container \(type.rawValue)")
        }
    }
}
