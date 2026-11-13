import Foundation
import AVFoundation
import CoreMedia

/// Values are stored exactly as CMTime numerators and denominators.
struct ProjectTime: Codable, Equatable {
    var value: Int64
    var timescale: Int32
    init(_ time: CMTime) { value = time.value; timescale = time.timescale }
    var time: CMTime { CMTime(value: value, timescale: timescale) }
}
struct ClipAdjustments: Codable, Equatable {
    var enabled = false
    var brightness: Float = 0
    var contrast: Float = 1
    var saturation: Float = 1
}
struct ProjectClip: Codable, Identifiable, Equatable {
    var id: UUID
    var filename: String
    var start: ProjectTime
    var duration: ProjectTime
    var adjustments: ClipAdjustments? = nil
    /// The app-owned original when this visual clip was imported as a photo.
    /// `filename` is its derived video source used by the shared compositor.
    var originalImage: String? = nil
}
struct ProjectAudio: Codable, Identifiable, Equatable {
    var id: UUID
    var filename: String
    var sourceStart: ProjectTime
    var duration: ProjectTime
    var timelineStart: ProjectTime
    var mix: AudioClipMix? = nil
}
struct ProjectCanvas: Codable, Equatable {
    var width: Double
    var height: Double
    var size: CGSize { CGSize(width: width, height: height) }
    init(_ size: CGSize) { width = size.width; height = size.height }
}
struct TimelineProject: Codable, Equatable {
    var id = UUID()
    var clips: [ProjectClip] = []
    var audio: [ProjectAudio] = []
    var canvas: ProjectCanvas? = nil
}

/// Single project store for the new timeline. Imported assets are owned, not temporary URLs.
struct TimelineProjectStore {
    let directory: URL
    var metadata: URL { directory.appendingPathComponent("timeline.json") }
    func prepare() throws { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
    func load() throws -> TimelineProject {
        try JSONDecoder().decode(TimelineProject.self, from: Data(contentsOf: metadata))
    }
    func save(_ project: TimelineProject) throws {
        try prepare()
        let data = try JSONEncoder().encode(project)
        try data.write(to: metadata, options: .atomic)
        guard try load() == project else { throw CocoaError(.fileWriteUnknown) }
    }
    func copyMedia(_ url: URL) throws -> String {
        try prepare()
        let filename = UUID().uuidString + "." + url.pathExtension
        try FileManager.default.copyItem(at: url, to: directory.appendingPathComponent(filename))
        return filename
    }
    func build(_ project: TimelineProject) async throws -> TimelineResult {
        let clips = project.clips.map { TimelineClip(url: directory.appendingPathComponent($0.filename), sourceRange: CMTimeRange(start: $0.start.time, duration: $0.duration.time), isStill: $0.originalImage != nil) }
        let audio = project.audio.map { TimelineAudio(url: directory.appendingPathComponent($0.filename), sourceRange: CMTimeRange(start: $0.sourceStart.time, duration: $0.duration.time), timelineStart: $0.timelineStart.time, mix: $0.mix ?? AudioClipMix()) }
        return try await TimelineEngine.build(clips: clips, audio: audio, canvas: project.canvas?.size)
    }
}
