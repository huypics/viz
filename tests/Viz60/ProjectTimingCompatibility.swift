import AVFoundation
import Foundation

@main struct ProjectTimingCompatibility {
    static func main() throws {
        let legacy = #"{"id":"C04B4F55-EE11-4D15-8804-1DA60DEFF642","clips":[{"id":"E6EF0922-2E42-473B-A4B4-B0BC6E057AB4","filename":"clip.mp4","start":{"value":0,"timescale":600},"duration":{"value":1800,"timescale":600}}],"audio":[]}"#
        var project = try JSONDecoder().decode(TimelineProject.self, from: Data(legacy.utf8))
        guard project.clips[0].speed == nil, project.clips[0].framing == nil,
              abs(project.clips[0].timelineDuration.seconds - 3) < 0.0001 else { fatalError("Older project timing changed") }
        project.clips[0].speed = 2
        project.clips[0].framing = ClipFraming(fill: true, zoom: 1.5, x: 0.2, y: -0.1)
        let previousFraming = #"{"fill":true,"zoom":1.5,"x":0.2,"y":-0.1}"#
        let decodedPrevious = try JSONDecoder().decode(ClipFraming.self, from: Data(previousFraming.utf8))
        guard decodedPrevious.rotationQuarterTurns == nil, decodedPrevious.crop == nil, decodedPrevious.isValid else { fatalError("Older framing did not decode") }
        project.clips[0].framing?.rotationQuarterTurns = 1
        project.clips[0].framing?.crop = CanvasCrop(x: 0.1, y: 0.2, width: 0.7, height: 0.6)
        let restored = try JSONDecoder().decode(TimelineProject.self, from: JSONEncoder().encode(project))
        guard restored == project, restored.clips[0].framing?.rotationQuarterTurns == 1, restored.clips[0].framing?.crop?.isValid == true,
              abs(restored.clips[0].timelineDuration.seconds - 1.5) < 0.0001 else { fatalError("New project state did not round-trip") }
        guard !CanvasCrop(x: 0.8, y: 0, width: 0.4, height: 1).isValid,
              !CanvasCrop(x: 0, y: 0, width: 0.01, height: 1).isValid else { fatalError("Invalid crop was accepted") }
        print("PASS legacy defaults and speed/framing project round trip")
    }
}
