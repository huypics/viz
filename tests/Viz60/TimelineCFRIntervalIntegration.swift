import CoreMedia
import Foundation

@main struct TimelineCFRIntervalIntegration {
    static func main() async throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let fps = Int32(CommandLine.arguments[2])!
        let sourceEnd = CMTime(value: 3, timescale: 1)
        for index in 0..<min(3, fps * 2) {
            let start = CMTime(value: Int64(index), timescale: fps)
            let next = CMTime(value: Int64(index + 1), timescale: fps)
            let inside = CMTime(value: Int64(index * 4 + 3), timescale: fps * 4)
            guard try await TimelineSampleInterval.contains(url: url, candidate: start, target: inside, sourceEnd: sourceEnd),
                  try await !TimelineSampleInterval.contains(url: url, candidate: start, target: next, sourceEnd: sourceEnd) else {
                fatalError("Incorrect frame interval at \(fps) fps, frame \(index)")
            }
        }
        print("PASS \(fps) fps rational frame intervals")
    }
}
