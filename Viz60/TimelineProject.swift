import Foundation
import AVFoundation
import CoreMedia

struct SoundAttribution: Codable, Equatable, Sendable {
    let title: String
    let creator: String
    let sourceURL: String
    let license: String
    let licenseURL: String
    var provider: String? = nil
}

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
/// Crop coordinates use the top-left of the already-framed project canvas.
struct CanvasCrop: Codable, Equatable {
    var x: Double = 0
    var y: Double = 0
    var width: Double = 1
    var height: Double = 1
    var isValid: Bool {
        x.isFinite && y.isFinite && width.isFinite && height.isFinite && x >= 0 && y >= 0 &&
        width >= 0.1 && height >= 0.1 && x + width <= 1.000001 && y + height <= 1.000001
    }
}

/// Framing is relative to the project canvas, after source orientation.
struct ClipFraming: Codable, Equatable {
    var fill = false
    var zoom: Double = 1
    var x: Double = 0
    var y: Double = 0
    /// Clockwise quarter turns, applied after the source's orientation metadata.
    /// Optional so projects written before rotation support remain readable.
    var rotationQuarterTurns: Int? = nil
    var crop: CanvasCrop? = nil
    var isValid: Bool {
        zoom.isFinite && (1...3).contains(zoom) && x.isFinite && (-1...1).contains(x) && y.isFinite && (-1...1).contains(y) && (0...3).contains(rotationQuarterTurns ?? 0) && (crop?.isValid ?? true)
    }
}
struct ProjectClip: Codable, Identifiable, Equatable {
    var id: UUID
    var filename: String
    var start: ProjectTime
    var duration: ProjectTime
    var adjustments: ClipAdjustments? = nil
    var framing: ClipFraming? = nil
    /// Source-time seconds per timeline second; absent in older projects means 1×.
    var speed: Double? = nil
    /// Gain controls for audio embedded in this source; absent in older projects.
    var sourceAudioMix: AudioClipMix? = nil
    /// PICS film preset catalog key; absent means Original for older projects.
    var filterName: String? = nil
    var filterIntensity: Double? = nil
    /// Fade-through-black at this clip's in and out points; nil means no transition.
    var transitionDuration: Double? = nil
    /// The app-owned original when this visual clip was imported as a photo.
    /// `filename` is its derived video source used by the shared compositor.
    var originalImage: String? = nil
    /// The source's color mode; images keep their original alongside an SDR proxy.
    var colorMode: MediaColorMode? = nil
    /// SDR working copy used only when a non-SDR video must enter the 8-bit compositor.
    var previewProxyFilename: String? = nil
    var playbackRate: Double { speed ?? 1 }
    var timelineDuration: CMTime {
        guard playbackRate.isFinite, (0.1...10).contains(playbackRate), originalImage == nil || playbackRate == 1 else { return .invalid }
        return CMTimeMultiplyByFloat64(duration.time, multiplier: 1 / playbackRate)
    }
}
struct ProjectAudio: Codable, Identifiable, Equatable {
    var id: UUID
    var filename: String
    var sourceStart: ProjectTime
    var duration: ProjectTime
    var timelineStart: ProjectTime
    var mix: AudioClipMix? = nil
    var attribution: SoundAttribution? = nil
}
struct ProjectCanvas: Codable, Equatable {
    var width: Double
    var height: Double
    var size: CGSize { CGSize(width: width, height: height) }
    init(_ size: CGSize) { width = size.width; height = size.height }
}
/// Positions and sizes are fractions of the persisted output canvas. Overlay
/// time ranges are expressed in the same rational timeline time as clips.
struct ProjectOverlay: Codable, Identifiable, Equatable {
    enum Content: String, Codable { case text, image }
    var id: UUID
    var content: Content
    var value: String
    var start: ProjectTime
    var duration: ProjectTime
    var x: Double = 0.5
    var y: Double = 0.5
    var width: Double = 0.4
    var rotation: Double = 0
    var opacity: Double = 1
    var fadeIn: Double? = nil
    var fadeOut: Double? = nil
    var font: String? = nil
    var weight: String? = nil
    var color: String? = nil
    var alignment: String? = nil
    var textScale: Double? = nil
    /// Offset into animated media retained when the leading edge is trimmed.
    var sourceOffset: ProjectTime? = nil
    var visible: Bool? = nil
    /// Non-nil for generated subtitle cues grouped by a single caption pass.
    var captionGroup: UUID? = nil
}
struct TimelineProject: Codable, Equatable {
    var id = UUID()
    var clips: [ProjectClip] = []
    var audio: [ProjectAudio] = []
    var canvas: ProjectCanvas? = nil
    var overlays: [ProjectOverlay]? = nil
    /// Export preference, absent in older projects (defaults to 30 fps).
    var outputFrameRate: Int? = nil
}

/// Single project store for the new timeline. Imported assets are owned, not temporary URLs.
struct TimelineProjectStore {
    let directory: URL
    var metadata: URL { directory.appendingPathComponent("timeline.json") }
    /// In UI-test builds, the namespace also identifies the one project that
    /// the test may modify. Never fall back to or overwrite another project.
    func verifyTestOwnership(_ projectID: UUID? = nil) throws {
        // Catalog entries must already exist. A stale navigation target may not
        // silently recreate a deleted project or import into a different store.
        let path = directory.standardizedFileURL
        let catalog = Viz60Storage.directory("Viz60Projects").standardizedFileURL
        if path.deletingLastPathComponent() == catalog {
            guard let expected = UUID(uuidString: path.lastPathComponent),
                  FileManager.default.fileExists(atPath: metadata.path),
                  projectID == nil || projectID == expected else { throw CocoaError(.fileReadNoSuchFile) }
            let saved = try JSONDecoder().decode(TimelineProject.self, from: Data(contentsOf: metadata))
            guard saved.id == expected else { throw CocoaError(.fileReadCorruptFile) }
        }
#if DEBUG
        if let namespace = ProcessInfo.processInfo.environment[Viz60Storage.testKey] {
            guard !Viz60Storage.invalidTestConfiguration, let namespaceID = UUID(uuidString: namespace) else { throw CocoaError(.fileWriteNoPermission) }
            let legacy = Viz60Storage.directory("Viz60Timeline").standardizedFileURL
            let expected: UUID
            if path == legacy { expected = namespaceID }
            else if path.deletingLastPathComponent() == catalog, let id = UUID(uuidString: path.lastPathComponent) { expected = id }
            else { throw CocoaError(.fileWriteNoPermission) }
            guard projectID == nil || projectID == expected else { throw CocoaError(.fileWriteNoPermission) }
            if FileManager.default.fileExists(atPath: metadata.path) {
                let saved = try JSONDecoder().decode(TimelineProject.self, from: Data(contentsOf: metadata))
                guard saved.id == expected else { throw CocoaError(.fileWriteNoPermission) }
            }
        }
#endif
    }
    func prepare() throws {
        try verifyTestOwnership()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    func load() throws -> TimelineProject {
        try verifyTestOwnership()
        let project = try JSONDecoder().decode(TimelineProject.self, from: Data(contentsOf: metadata))
        try verifyTestOwnership(project.id)
        return project
    }
    func save(_ project: TimelineProject) throws {
        try verifyTestOwnership(project.id)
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
    /// PhotosTransfer has already copied this provider file into our temporary
    /// directory. Adopt it into the project instead of copying a 4K movie twice.
    func adoptMedia(_ url: URL) throws -> String {
        try prepare()
        let filename = UUID().uuidString + "." + url.pathExtension
        let destination = directory.appendingPathComponent(filename)
        do {
            try FileManager.default.moveItem(at: url, to: destination)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: url, to: destination)
        }
        return filename
    }
    func build(_ project: TimelineProject, usePlaybackProxies: Bool = false) async throws -> TimelineResult {
        let needsSDRWorkingCopy = project.clips.count > 1 && project.clips.contains { $0.originalImage == nil && $0.colorMode.map { $0 != .sdr } == true }
        if needsSDRWorkingCopy && project.clips.contains(where: { $0.originalImage == nil && $0.colorMode.map { $0 != .sdr } == true && $0.previewProxyFilename == nil }) {
            throw TimelineError.unsupportedColorProcessing
        }
        let clips = project.clips.map { clip -> TimelineClip in
            let useProxy = clip.originalImage == nil && clip.previewProxyFilename != nil &&
                (usePlaybackProxies || (needsSDRWorkingCopy && clip.colorMode.map { $0 != .sdr } == true))
            let filename = useProxy ? clip.previewProxyFilename : nil
            return TimelineClip(url: directory.appendingPathComponent(filename ?? clip.filename), sourceRange: CMTimeRange(start: clip.start.time, duration: clip.duration.time), isStill: clip.originalImage != nil, mix: clip.sourceAudioMix ?? AudioClipMix(), speed: clip.playbackRate, colorMode: (clip.originalImage != nil || useProxy) ? .sdr : clip.colorMode, transitionDuration: clip.transitionDuration ?? 0)
        }
        let audio = project.audio.map { TimelineAudio(url: directory.appendingPathComponent($0.filename), sourceRange: CMTimeRange(start: $0.sourceStart.time, duration: $0.duration.time), timelineStart: $0.timelineStart.time, mix: $0.mix ?? AudioClipMix()) }
        var canvas = project.canvas?.size
        if usePlaybackProxies, let size = canvas, max(size.width, size.height) > 1920 {
            let scale = 1920 / max(size.width, size.height)
            func even(_ value: CGFloat) -> CGFloat { max(2, (value / 2).rounded() * 2) }
            canvas = CGSize(width: even(size.width * scale), height: even(size.height * scale))
        }
        return try await TimelineEngine.build(clips: clips, audio: audio, canvas: canvas)
    }
}
