import Foundation

nonisolated struct Adjustments: Codable, Hashable, Sendable {
    var brightness = 0.0
    var contrast = 0.0
    var saturation = 0.0
    var shadows = 0.0
    var vibrance = 0.0
    var grain = 0.0
    var softness = 0.0
}

nonisolated struct AudioLayer: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable { case music, sound, imported, voice }
    var id = UUID()
    var kind: Kind
    var name: String
    var filename: String
    var start: Double
    var sourceOffset = 0.0
    var sourceDuration: Double?
    var duration: Double
    var volume = 0.7
    var fadeIn = 0.0
    var fadeOut = 0.0
    var loop = false
    var muted = false
}

nonisolated struct StickerLayer: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var filename: String
    var start: Double
    var end: Double
    var centerX = 0.5
    var centerY = 0.5
    var width = 0.32
    var rotation = 0.0
    var opacity = 1.0
    var loop = true
}

nonisolated struct ImageOverlayLayer: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var filename: String
    var start: Double
    var end: Double
    var centerX = 0.5
    var centerY = 0.5
    var width = 0.5
    var rotation = 0.0
    var opacity = 1.0
}

nonisolated struct TextLayer: Codable, Hashable, Identifiable, Sendable {
    enum Alignment: String, Codable, Sendable { case left, center, right }
    enum Effect: String, Codable, Sendable { case none, outline, shadow, glow, neon, highlight }
    enum Animation: String, Codable, Sendable { case none, fade, slide, zoom, pop, bounce, typewriter }
    var id = UUID()
    var text = "Your text"
    var fontChoice = 20
    var fontSize = 72.0 // Reference pixels at a 1080-pixel video width.
    var color = "#FFFFFF"
    var opacity = 1.0
    var alignment: Alignment = .center
    var letterSpacing = 0.0
    var lineSpacing = 0.0
    var strokeWidth = 0.0
    var shadow = false
    var backgroundColor = "#000000"
    var backgroundOpacity = 0.0
    var roundedBackground = true
    var effect: Effect = .none
    var animation: Animation = .none
    var animationDuration = 0.45
    var start: Double
    var end: Double
    var centerX = 0.5
    var centerY = 0.5
    var scale = 1.0
    var rotation = 0.0
}

/// Non-destructive framing in the source's upright coordinate space.
nonisolated struct ClipCrop: Codable, Hashable, Sendable {
    enum Aspect: String, Codable, CaseIterable, Sendable {
        case original, landscape, portrait, square, twoThree, threeTwo, custom
        var ratio: Double? {
            switch self {
            case .original: nil
            case .landscape: 16.0 / 9
            case .portrait: 9.0 / 16
            case .square: 1
            case .twoThree: 2.0 / 3
            case .threeTwo: 3.0 / 2
            case .custom: nil
            }
        }
    }
    var aspect: Aspect = .original
    var customRatio = 1.0
    var zoom = 1.0
    /// -1...1 displacement within the remaining safe source bounds.
    var offsetX = 0.0
    var offsetY = 0.0
}

/// Ordered, non-destructive main-track media. Starts are derived from order so reordering
/// cannot leave stale absolute timestamps in a saved project.
nonisolated struct MainTrackItem: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable { case video, image }
    var id = UUID()
    var kind: Kind
    var filename: String
    var sourceIn = 0.0
    var sourceOut: Double
    var sourceDuration: Double?
    var speed = 1.0
    var rotationDegrees = 0.0
    var crop: ClipCrop?
    // Nil inherits the legacy project grade, preserving old projects on load.
    var filterOverride: String?
    var intensityOverride: Double?
    var adjustmentsOverride: Adjustments?
    var sourceVolume = 0.8
    var muted = false
    var fadeIn = 0.0
    var fadeOut = 0.0
    var timelineDuration: Double { kind == .image ? max(0.1, sourceOut) : max(0.1, sourceOut - sourceIn) / max(0.1, speed) }
    enum CodingKeys: String, CodingKey {
        case id, kind, filename, sourceIn, sourceOut, sourceDuration, speed, rotationDegrees, crop, sourceVolume, muted, fadeIn, fadeOut, filterOverride, intensityOverride, adjustmentsOverride
    }
    init(id: UUID = UUID(), kind: Kind, filename: String, sourceIn: Double = 0, sourceOut: Double,
         sourceDuration: Double? = nil, speed: Double = 1, rotationDegrees: Double = 0,
         sourceVolume: Double = 0.8, muted: Bool = false, fadeIn: Double = 0, fadeOut: Double = 0) {
        self.id = id; self.kind = kind; self.filename = filename; self.sourceIn = sourceIn
        self.sourceOut = sourceOut; self.sourceDuration = sourceDuration; self.speed = speed
        self.rotationDegrees = rotationDegrees; self.sourceVolume = sourceVolume; self.muted = muted
        self.fadeIn = fadeIn; self.fadeOut = fadeOut
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decode(Kind.self, forKey: .kind)
        filename = try c.decode(String.self, forKey: .filename)
        sourceIn = try c.decodeIfPresent(Double.self, forKey: .sourceIn) ?? 0
        sourceOut = try c.decode(Double.self, forKey: .sourceOut)
        sourceDuration = try c.decodeIfPresent(Double.self, forKey: .sourceDuration)
        speed = try c.decodeIfPresent(Double.self, forKey: .speed) ?? 1
        rotationDegrees = try c.decodeIfPresent(Double.self, forKey: .rotationDegrees) ?? 0
        crop = try c.decodeIfPresent(ClipCrop.self, forKey: .crop)
        filterOverride = try c.decodeIfPresent(String.self, forKey: .filterOverride)
        intensityOverride = try c.decodeIfPresent(Double.self, forKey: .intensityOverride)
        adjustmentsOverride = try c.decodeIfPresent(Adjustments.self, forKey: .adjustmentsOverride)
        sourceVolume = try c.decodeIfPresent(Double.self, forKey: .sourceVolume) ?? 0.8
        muted = try c.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        fadeIn = try c.decodeIfPresent(Double.self, forKey: .fadeIn) ?? 0
        fadeOut = try c.decodeIfPresent(Double.self, forKey: .fadeOut) ?? 0
    }
}

nonisolated struct VideoProject: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var title: String
    var mediaFilename: String
    var createdAt = Date()
    var lastEditedAt: Date?
    var trimStart = 0.0
    var trimEnd: Double
    var sourceDuration: Double
    var filter = "Original"
    var intensity = 1.0
    var adjustments = Adjustments()
    var speed = 1.0
    var rotationQuarterTurns = 0
    var rotationDegrees = 0.0
    var crop: ClipCrop?
    var effectiveRotationDegrees: Double { Double(rotationQuarterTurns) * 90 + rotationDegrees }
    var sourceVolume = 0.8
    var sourceMuted = false
    var sourceFadeIn = 0.0
    var sourceFadeOut = 0.0
    var audioLayers: [AudioLayer] = []
    var stickerLayers: [StickerLayer] = []
    var textLayers: [TextLayer] = []
    var imageOverlays: [ImageOverlayLayer] = []
    /// Nil preserves the original single-clip project format and renderer until an append.
    var mainTrack: [MainTrackItem]? = nil

    var duration: Double { mainTrack?.reduce(0) { $0 + $1.timelineDuration } ?? max(0, trimEnd - trimStart) }
    var playbackDuration: Double { mainTrack == nil ? duration / max(0.1, speed) : duration }
    var timelineItems: [MainTrackItem] {
        if let mainTrack { return mainTrack }
        var item = MainTrackItem(id: id, kind: .video, filename: mediaFilename, sourceIn: trimStart,
                                 sourceOut: trimEnd, sourceDuration: sourceDuration, speed: speed, rotationDegrees: effectiveRotationDegrees,
                                 sourceVolume: sourceVolume, muted: sourceMuted, fadeIn: sourceFadeIn, fadeOut: sourceFadeOut)
        item.crop = crop
        return [item]
    }
    mutating func remapLayerTimes(after boundary: Double, by delta: Double) {
        guard abs(delta) > 0.000_001 else { return }
        func shifted(_ time: Double) -> Double { time >= boundary ? max(0, time + delta) : time }
        for index in textLayers.indices {
            textLayers[index].start = shifted(textLayers[index].start)
            textLayers[index].end = max(textLayers[index].start + 0.05, shifted(textLayers[index].end))
        }
        for index in stickerLayers.indices {
            stickerLayers[index].start = shifted(stickerLayers[index].start)
            stickerLayers[index].end = max(stickerLayers[index].start + 0.05, shifted(stickerLayers[index].end))
        }
        for index in imageOverlays.indices {
            imageOverlays[index].start = shifted(imageOverlays[index].start)
            imageOverlays[index].end = max(imageOverlays[index].start + 0.05, shifted(imageOverlays[index].end))
        }
        for index in audioLayers.indices {
            let start = shifted(audioLayers[index].start)
            let end = shifted(audioLayers[index].start + audioLayers[index].duration)
            audioLayers[index].start = start
            audioLayers[index].duration = max(0.05, end - start)
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, title, mediaFilename, createdAt, lastEditedAt, trimStart, trimEnd, sourceDuration, filter, intensity, adjustments, speed, rotationQuarterTurns, rotationDegrees, crop, sourceVolume, sourceMuted, sourceFadeIn, sourceFadeOut, audioLayers, stickerLayers, textLayers, imageOverlays, mainTrack
    }
    init(id: UUID = UUID(), title: String, mediaFilename: String, createdAt: Date = Date(), lastEditedAt: Date? = nil,
         trimStart: Double = 0, trimEnd: Double, sourceDuration: Double, filter: String = "Original", intensity: Double = 1,
         adjustments: Adjustments = Adjustments(), audioLayers: [AudioLayer] = [], stickerLayers: [StickerLayer] = [], textLayers: [TextLayer] = [], imageOverlays: [ImageOverlayLayer] = []) {
        self.id = id; self.title = title; self.mediaFilename = mediaFilename; self.createdAt = createdAt
        self.lastEditedAt = lastEditedAt; self.trimStart = trimStart; self.trimEnd = trimEnd
        self.sourceDuration = sourceDuration; self.filter = filter; self.intensity = intensity
        self.adjustments = adjustments; self.audioLayers = audioLayers; self.stickerLayers = stickerLayers; self.textLayers = textLayers; self.imageOverlays = imageOverlays
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        mediaFilename = try c.decode(String.self, forKey: .mediaFilename)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        lastEditedAt = try c.decodeIfPresent(Date.self, forKey: .lastEditedAt)
        trimStart = try c.decode(Double.self, forKey: .trimStart)
        trimEnd = try c.decode(Double.self, forKey: .trimEnd)
        sourceDuration = try c.decode(Double.self, forKey: .sourceDuration)
        filter = try c.decode(String.self, forKey: .filter)
        intensity = try c.decode(Double.self, forKey: .intensity)
        adjustments = try c.decode(Adjustments.self, forKey: .adjustments)
        speed = try c.decodeIfPresent(Double.self, forKey: .speed) ?? 1
        rotationQuarterTurns = try c.decodeIfPresent(Int.self, forKey: .rotationQuarterTurns) ?? 0
        rotationDegrees = try c.decodeIfPresent(Double.self, forKey: .rotationDegrees) ?? 0
        crop = try c.decodeIfPresent(ClipCrop.self, forKey: .crop)
        sourceVolume = try c.decodeIfPresent(Double.self, forKey: .sourceVolume) ?? 0.8
        sourceMuted = try c.decodeIfPresent(Bool.self, forKey: .sourceMuted) ?? false
        sourceFadeIn = try c.decodeIfPresent(Double.self, forKey: .sourceFadeIn) ?? 0
        sourceFadeOut = try c.decodeIfPresent(Double.self, forKey: .sourceFadeOut) ?? 0
        audioLayers = try c.decodeIfPresent([AudioLayer].self, forKey: .audioLayers) ?? []
        stickerLayers = try c.decodeIfPresent([StickerLayer].self, forKey: .stickerLayers) ?? []
        textLayers = try c.decodeIfPresent([TextLayer].self, forKey: .textLayers) ?? []
        imageOverlays = try c.decodeIfPresent([ImageOverlayLayer].self, forKey: .imageOverlays) ?? []
        mainTrack = try c.decodeIfPresent([MainTrackItem].self, forKey: .mainTrack)
    }
}

nonisolated enum ProjectStore {
    static var root: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("VizProjects", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func mediaURL(for project: VideoProject) -> URL {
        root.appendingPathComponent(project.id.uuidString).appendingPathComponent(project.mediaFilename)
    }

    static func mediaURL(for project: VideoProject, item: MainTrackItem) -> URL {
        root.appendingPathComponent(project.id.uuidString).appendingPathComponent(item.filename)
    }

    static func audioURL(for project: VideoProject, filename: String) -> URL {
        root.appendingPathComponent(project.id.uuidString).appendingPathComponent(filename)
    }

    static func load() -> [VideoProject] {
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { try? Data(contentsOf: $0.appendingPathComponent("project.json")) }
            .compactMap { try? JSONDecoder().decode(VideoProject.self, from: $0) }
            .sorted { ($0.lastEditedAt ?? $0.createdAt) > ($1.lastEditedAt ?? $1.createdAt) }
    }

    static func save(_ project: VideoProject) throws {
        let folder = root.appendingPathComponent(project.id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(project).write(to: folder.appendingPathComponent("project.json"), options: .atomic)
    }

    static func delete(_ project: VideoProject) throws {
        try FileManager.default.removeItem(at: root.appendingPathComponent(project.id.uuidString, isDirectory: true))
    }

    /// Copy the complete owned project directory so future media and edit changes are independent.
    static func duplicate(_ project: VideoProject) throws -> VideoProject {
        let source = root.appendingPathComponent(project.id.uuidString, isDirectory: true)
        guard FileManager.default.fileExists(atPath: source.appendingPathComponent("project.json").path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        var copy = project
        copy.id = UUID()
        copy.createdAt = .now
        copy.lastEditedAt = .now
        let destination = root.appendingPathComponent(copy.id.uuidString, isDirectory: true)
        do {
            try FileManager.default.copyItem(at: source, to: destination)
            try save(copy)
            return copy
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    static func importVideo(_ source: URL, duration: Double, moveSource: Bool = false) async throws -> VideoProject {
        let filename = "source." + (source.pathExtension.isEmpty ? "mov" : source.pathExtension.lowercased())
        let project = VideoProject(title: source.deletingPathExtension().lastPathComponent, mediaFilename: filename, trimEnd: duration, sourceDuration: duration)
        let target = mediaURL(for: project)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            try await Task.detached(priority: .userInitiated) {
                if moveSource { try FileManager.default.moveItem(at: source, to: target) }
                else { try FileManager.default.copyItem(at: source, to: target) }
            }.value
            try save(project)
            return project
        } catch {
            try? FileManager.default.removeItem(at: target.deletingLastPathComponent())
            throw error
        }
    }

    static func importImage(_ source: URL, moveSource: Bool = false) async throws -> VideoProject {
        let filename = "source." + (source.pathExtension.isEmpty ? "jpg" : source.pathExtension.lowercased())
        var project = VideoProject(title: source.deletingPathExtension().lastPathComponent,
                                   mediaFilename: filename, trimEnd: 3, sourceDuration: 3)
        project.mainTrack = [MainTrackItem(kind: .image, filename: filename, sourceOut: 3)]
        let target = mediaURL(for: project)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            try await Task.detached(priority: .userInitiated) {
                if moveSource { try FileManager.default.moveItem(at: source, to: target) }
                else { try FileManager.default.copyItem(at: source, to: target) }
            }.value
            try save(project)
            return project
        } catch {
            try? FileManager.default.removeItem(at: target.deletingLastPathComponent())
            throw error
        }
    }
}
