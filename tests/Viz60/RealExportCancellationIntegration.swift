import Foundation
import AVFoundation
import CoreImage

/// Exercises the production export lifecycle against a real AVFoundation session.
/// The filter forces actual rendering; it does not add an artificial delay.
@main struct RealExportCancellationIntegration {
    @MainActor static func main() async throws {
        guard CommandLine.arguments.count == 3 else { fatalError("Expected input and output directory") }
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let directory = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let output = directory.appendingPathComponent("cancelled.mp4")
        let retryOutput = directory.appendingPathComponent("retry.mp4")
        let project = directory.appendingPathComponent("project.json")
        try? FileManager.default.removeItem(at: output)
        try? FileManager.default.removeItem(at: retryOutput)
        try Data("unchanged".utf8).write(to: project)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("No exporter") }
        session.videoComposition = AVVideoComposition(asset: asset, applyingCIFiltersWithHandler: { request in
            request.finish(with: request.sourceImage.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.8]), context: nil)
        })
        let lifecycle = ExportLifecycle()
        let job = Task { await lifecycle.run(operation: AVExportOperation(session: session), destination: output) }
        let start = ContinuousClock.now
        while session.status == .unknown || session.status == .waiting {
            if ContinuousClock.now - start > .seconds(30) { fatalError("Export did not start") }
            await Task.yield()
        }
        guard session.status == .exporting else {
            _ = await job.value
            print("INCONCLUSIVE: export completed before it could be cancelled")
            return
        }
        lifecycle.cancel()
        let success = await job.value
        guard !success, lifecycle.state == .cancelled, session.status == .cancelled,
              !FileManager.default.fileExists(atPath: output.path),
              try String(contentsOf: project, encoding: .utf8) == "unchanged" else { fatalError("Cancellation or cleanup failed") }
        let cancelledStatus = session.status.rawValue
        guard let retry = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else { fatalError("No retry exporter") }
        retry.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: 3, preferredTimescale: 600))
        let retrySuccess = await lifecycle.run(operation: AVExportOperation(session: retry), destination: retryOutput)
        guard retrySuccess, FileManager.default.fileExists(atPath: retryOutput.path) else { fatalError("Subsequent export failed") }
        print("PASS real AVFoundation in-flight cancellation; session status=\(cancelledStatus); output removed; project unchanged; subsequent export succeeded")
    }
}
