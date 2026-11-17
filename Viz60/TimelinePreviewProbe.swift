#if DEBUG
import Foundation
import AVFoundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers

/// DEBUG parity evidence from the editor's actual AVPlayerItemVideoOutput, not the display.
@MainActor enum TimelinePreviewProbe {
    static func capture(player: AVPlayer, export: URL) async {
        guard let item = player.currentItem else { return }
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ])
        item.add(output)
        defer { item.remove(output) }
        player.pause()
        let original = player.currentTime()
        let context = CIContext(options: [.cacheIntermediates: false])
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var rows: [[String: Any]] = []
        for (index, seconds) in [1.0, 2.9, 3.1, 4.0, 5.5].enumerated() {
            let requested = CMTime(seconds: seconds, preferredTimescale: 60000)
            let completed = await player.seek(to: requested, toleranceBefore: .zero, toleranceAfter: .zero)
            var result: CVPixelBuffer?
            var presented = CMTime.invalid
            var staleFrames = 0
            var noNewFramePolls = 0
            for _ in 0..<30 {
                let hasNewFrame = output.hasNewPixelBuffer(forItemTime: requested)
                if !hasNewFrame {
                    noNewFramePolls += 1
                    try? await Task.sleep(for: .milliseconds(50))
                    continue
                }
                result = output.copyPixelBuffer(forItemTime: requested, itemTimeForDisplay: &presented)
                if result != nil, presented.isNumeric, abs(presented.seconds - seconds) <= 1.0 / 30.0 + 0.002 { break }
                if result != nil {
                    staleFrames += 1
                }
                result = nil
                try? await Task.sleep(for: .milliseconds(50))
            }
            var row: [String: Any] = ["requested": seconds, "seekCompleted": completed, "staleFrames": staleFrames,
                                      "noNewFramePolls": noNewFramePolls]
            if let result, presented.isNumeric,
               let cg = context.createCGImage(CIImage(cvPixelBuffer: result), from: CGRect(x: 0, y: 0, width: CVPixelBufferGetWidth(result), height: CVPixelBufferGetHeight(result))) {
                let name = "parity-player-\(index).png"
                let url = dir.appendingPathComponent(name)
                if let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
                    CGImageDestinationAddImage(destination, cg, nil)
                    if CGImageDestinationFinalize(destination) { row["file"] = name; row["presented"] = presented.seconds }
                }
            }
            rows.append(row)
        }
        _ = await player.seek(to: original, toleranceBefore: .zero, toleranceAfter: .zero)
        let report: [String: Any] = ["export": export.lastPathComponent, "samples": rows]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: dir.appendingPathComponent("player-parity.json"), options: .atomic)
        }
    }
}
#endif
