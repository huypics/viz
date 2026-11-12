import Foundation
import AVFoundation
import Combine
import CoreMedia

@MainActor final class TimelineEditorModel: ObservableObject {
    @Published private(set) var project = TimelineProject()
    @Published var error: String?
    @Published var busy = false
    @Published var selected: UUID?
    @Published private(set) var output: URL?
    @Published private(set) var playhead = 0.0
    private var observer: Any?
    var isScrubbing = false
    let player = AVPlayer()
    private var history: [TimelineProject] = []
    private var redoHistory: [TimelineProject] = []
    var canUndo: Bool { history.last.map { !$0.clips.isEmpty } ?? false }
    var canRedo: Bool { !redoHistory.isEmpty }
    var timelineDuration: Double { project.clips.reduce(0) { $0 + $1.duration.time.seconds } }
    var canSplit: Bool {
        guard let selected, let index = project.clips.firstIndex(where: { $0.id == selected }) else { return false }
        let beginning = project.clips.prefix(index).reduce(0.0) { $0 + $1.duration.time.seconds }
        let offset = playhead - beginning
        return offset > 0.1 && offset < project.clips[index].duration.time.seconds - 0.1
    }
    var canMoveEarlier: Bool { selected.flatMap { id in project.clips.firstIndex { $0.id == id } }.map { $0 > 0 } ?? false }
    var canMoveLater: Bool { selected.flatMap { id in project.clips.firstIndex { $0.id == id } }.map { $0 + 1 < project.clips.count } ?? false }
    func mediaURL(for clip: ProjectClip) -> URL { store.directory.appendingPathComponent(clip.filename) }
    private let store: TimelineProjectStore = {
        var name = "Viz60Timeline"
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-Viz60TimelineFixture") || args.contains("-Viz60TimelineIsolated") {
            if let index = args.firstIndex(of: "-Viz60TimelineTestID"), args.indices.contains(index + 1), let id = UUID(uuidString: args[index + 1]) {
                name = "Viz60TimelineUITest-" + id.uuidString
            } else { name = "Viz60TimelineUITest" }
        }
        #endif
        return TimelineProjectStore(directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(name, isDirectory: true))
    }()
    init() {
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 20), queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in if time.seconds.isFinite, let self, !self.isScrubbing { self.playhead = time.seconds } }
        }
        busy = true; Task { await reopen(); busy = false }
    }
    deinit { if let observer { player.removeTimeObserver(observer) } }
    func seek(_ seconds: Double) {
        let clamped = max(0, min(seconds, timelineDuration)); playhead = clamped
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
    }
    private func reopen() async {
        guard FileManager.default.fileExists(atPath: store.metadata.path) else { return }
        do { let saved = try store.load(); try await install(saved, remember: false) }
        catch { self.error = error.localizedDescription }
    }
    private func install(_ next: TimelineProject, remember: Bool = true) async throws {
        guard !next.clips.isEmpty else { throw TimelineError.empty }
        let built = try await store.build(next)
        let videoComposition = try await filteredComposition(for: next, asset: built.asset)
        try store.save(next)
        if remember { history.append(project); redoHistory.removeAll() }
        let previousTime = playhead
        let item = AVPlayerItem(asset: built.asset)
        item.videoComposition = videoComposition
        player.pause(); player.replaceCurrentItem(with: item); project = next; output = nil
        seek(previousTime)
    }
    private func filteredComposition(for project: TimelineProject, asset: AVAsset) async throws -> AVVideoComposition? {
        guard project.clips.contains(where: { $0.adjustments?.enabled == true }) else { return nil }
        var cursor = CMTime.zero
        let segments = project.clips.map { clip in
            let range = CMTimeRange(start: cursor, duration: clip.duration.time)
            cursor = CMTimeAdd(cursor, clip.duration.time)
            let adjustment = clip.adjustments ?? ClipAdjustments()
            let settings = adjustment.enabled
                ? VideoEffectSettings(brightness: adjustment.brightness, contrast: adjustment.contrast, saturation: adjustment.saturation)
                : VideoEffectSettings(brightness: 0, contrast: 1, saturation: 1)
            return EffectSegment(timeRange: range, settings: settings)
        }
        return try await VideoEffects().composition(asset: asset, segments: segments)
    }
    func setAdjustments(_ id: UUID, _ adjustments: ClipAdjustments) async {
        guard !busy, let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        guard project.clips[index].adjustments != adjustments else { return }
        busy = true; defer { busy = false }
        var next = project; next.clips[index].adjustments = adjustments
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func add(_ result: Result<URL, Error>, audio: Bool) async {
        guard !busy else { return }; busy = true; defer { busy = false }
        do {
            let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
            let store = self.store
            let name = try await Task.detached { try store.copyMedia(url) }.value
            let asset = AVURLAsset(url: store.directory.appendingPathComponent(name))
            let duration = try await asset.load(.duration)
            guard duration.isNumeric && duration.seconds > 0 else { throw TimelineError.invalidRange }
            var next = project
            if audio {
                let timelineDuration = next.clips.reduce(CMTime.zero) { CMTimeAdd($0, $1.duration.time) }
                let position = CMTime(seconds: 0.5, preferredTimescale: 600)
                let maxDuration = CMTimeSubtract(timelineDuration, position)
                guard CMTimeCompare(maxDuration, .zero) > 0 else { throw TimelineError.invalidRange }
                next.audio.append(ProjectAudio(id: UUID(), filename: name, sourceStart: ProjectTime(.zero), duration: ProjectTime(CMTimeMinimum(duration, maxDuration)), timelineStart: ProjectTime(position)))
            } else {
                next.clips.append(ProjectClip(id: UUID(), filename: name, start: ProjectTime(.zero), duration: ProjectTime(duration)))
            }
            try await install(next)
        } catch {
            if (error as NSError).code != NSUserCancelledError { self.error = error.localizedDescription }
        }
    }
    func move(_ id: UUID, by delta: Int) async {
        guard !busy, let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        let target = index + delta
        guard project.clips.indices.contains(target) else { return }
        busy = true; defer { busy = false }
        var next = project; next.clips.swapAt(index, target)
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func reorder(_ sourceID: UUID, before targetID: UUID) async {
        guard !busy, let source = project.clips.firstIndex(where: { $0.id == sourceID }),
              let target = project.clips.firstIndex(where: { $0.id == targetID }), source != target else { return }
        busy = true; defer { busy = false }
        var next = project
        let clip = next.clips.remove(at: source)
        next.clips.insert(clip, at: min(target, next.clips.count))
        do { try await install(next); selected = sourceID } catch { self.error = error.localizedDescription }
    }
    func trim(_ id: UUID, startEdge: Bool, delta: Double) async {
        guard !busy, delta.isFinite, let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        let original = project.clips[index]
        let minimum = 0.1
        busy = true; defer { busy = false }
        let asset = AVURLAsset(url: store.directory.appendingPathComponent(original.filename))
        let length: CMTime
        do { length = try await asset.load(.duration) }
        catch { self.error = error.localizedDescription; return }
        let available = max(0, length.seconds - original.start.time.seconds - original.duration.time.seconds)
        let actual = startEdge ? min(max(delta, -original.start.time.seconds), original.duration.time.seconds - minimum)
                               : min(max(delta, minimum - original.duration.time.seconds), available)
        guard abs(actual) > 0.001 else { return }
        var next = project
        let shift = CMTime(seconds: actual, preferredTimescale: 60000)
        if startEdge {
            next.clips[index].start = ProjectTime(CMTimeAdd(original.start.time, shift))
            next.clips[index].duration = ProjectTime(CMTimeSubtract(original.duration.time, shift))
        } else { next.clips[index].duration = ProjectTime(CMTimeAdd(original.duration.time, shift)) }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func moveAudio(_ id: UUID, delta: Double) async {
        guard !busy, delta.isFinite, let index = project.audio.firstIndex(where: { $0.id == id }) else { return }
        var next = project
        let layer = next.audio[index]
        let maximum = max(0, timelineDuration - layer.duration.time.seconds)
        let time = min(maximum, max(0, layer.timelineStart.time.seconds + delta))
        guard abs(time - layer.timelineStart.time.seconds) > 0.001 else { return }
        next.audio[index].timelineStart = ProjectTime(CMTime(seconds: time, preferredTimescale: 60000))
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func trimAudio(_ id: UUID, startEdge: Bool, delta: Double) async {
        guard !busy, delta.isFinite, let index = project.audio.firstIndex(where: { $0.id == id }) else { return }
        let original = project.audio[index]
        busy = true; defer { busy = false }
        let asset = AVURLAsset(url: store.directory.appendingPathComponent(original.filename))
        let length: CMTime
        do { length = try await asset.load(.duration) } catch { self.error = error.localizedDescription; return }
        let minimum = 0.1
        let maximumExtension = max(0, min(length.seconds - original.sourceStart.time.seconds - original.duration.time.seconds,
                                          timelineDuration - original.timelineStart.time.seconds - original.duration.time.seconds))
        let actual: Double
        if startEdge {
            actual = min(max(delta, max(-original.sourceStart.time.seconds, -original.timelineStart.time.seconds)), original.duration.time.seconds - minimum)
        } else { actual = min(max(delta, minimum - original.duration.time.seconds), maximumExtension) }
        guard abs(actual) > 0.001 else { return }
        let shift = CMTime(seconds: actual, preferredTimescale: 60000)
        var next = project
        if startEdge {
            next.audio[index].sourceStart = ProjectTime(CMTimeAdd(original.sourceStart.time, shift))
            next.audio[index].timelineStart = ProjectTime(CMTimeAdd(original.timelineStart.time, shift))
            next.audio[index].duration = ProjectTime(CMTimeSubtract(original.duration.time, shift))
        } else { next.audio[index].duration = ProjectTime(CMTimeAdd(original.duration.time, shift)) }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func splitSelected() async {
        guard !busy, canSplit, let selected, let index = project.clips.firstIndex(where: { $0.id == selected }) else { return }
        let beginning = project.clips.prefix(index).reduce(0.0) { $0 + $1.duration.time.seconds }
        let offset = CMTime(seconds: playhead - beginning, preferredTimescale: 60000)
        let old = project.clips[index]
        var next = project
        next.clips[index].duration = ProjectTime(offset)
        next.clips.insert(ProjectClip(id: UUID(), filename: old.filename, start: ProjectTime(CMTimeAdd(old.start.time, offset)), duration: ProjectTime(CMTimeSubtract(old.duration.time, offset)), adjustments: old.adjustments), at: index + 1)
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func deleteSelected() async {
        guard !busy, let selected, project.clips.count > 1,
              let index = project.clips.firstIndex(where: { $0.id == selected }) else { return }
        var next = project; next.clips.remove(at: index)
        busy = true; defer { busy = false }
        do { try await install(next); self.selected = nil } catch { self.error = error.localizedDescription }
    }
    func undo() async {
        guard !busy, let prior = history.last, !prior.clips.isEmpty else { return }
        busy = true; defer { busy = false }
        do { let current = project; try await install(prior, remember: false); history.removeLast(); redoHistory.append(current) }
        catch { self.error = error.localizedDescription }
    }
    func redo() async {
        guard !busy, let next = redoHistory.last else { return }
        busy = true; defer { busy = false }
        do { let current = project; try await install(next, remember: false); redoHistory.removeLast(); history.append(current) }
        catch { self.error = error.localizedDescription }
    }
    func export() async {
        guard !busy, !project.clips.isEmpty else { return }; busy = true; defer { busy = false }
        do {
            let built = try await store.build(project)
            guard let session = AVAssetExportSession(asset: built.asset, presetName: AVAssetExportPresetHighestQuality) else { throw TimelineError.missingVideo }
            session.videoComposition = try await filteredComposition(for: project, asset: built.asset)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("timeline-\(UUID().uuidString).mp4")
            do { try await session.export(to: url, as: .mp4); output = url }
            catch { try? FileManager.default.removeItem(at: url); throw error }
        } catch { self.error = error.localizedDescription }
    }
}
