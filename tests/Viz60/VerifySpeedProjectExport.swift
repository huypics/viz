import AVFoundation
import Foundation

/// Saved source durations divided by saved rates define the timeline. Allow one
/// 30 fps frame plus 2 ms for export rounding, and require video/audio tracks.
@main struct VerifySpeedProjectExport {
    static func main() async throws {
        let project = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]
        let clips = project["clips"] as! [[String: Any]]
        var expected = 0.0
        for clip in clips {
            let duration = clip["duration"] as! [String: NSNumber]
            let rate = (clip["speed"] as? NSNumber)?.doubleValue ?? 1
            guard rate.isFinite, (0.1...10).contains(rate) else { fatalError("Invalid saved rate") }
            expected += duration["value"]!.doubleValue / duration["timescale"]!.doubleValue / rate
        }
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
        let actual = try await asset.load(.duration).seconds
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        print("expected=\(expected) actual=\(actual) errorMs=\(1000 * (actual - expected)) videoTracks=\(video.count) audioTracks=\(audio.count)")
        guard abs(actual - expected) <= 1.0 / 30 + 0.002, !video.isEmpty, !audio.isEmpty else { fatalError("Export differs from saved timeline") }
        print("PASS speed project export duration and track presence")
    }
}
