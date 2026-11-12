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
    let player = AVPlayer()
    private var history: [TimelineProject] = []
    private var redoHistory: [TimelineProject] = []
    var canUndo: Bool { history.last.map { !$0.clips.isEmpty } ?? false }
    var canRedo: Bool { !redoHistory.isEmpty }
    var canMoveEarlier: Bool { selected.flatMap { id in project.clips.firstIndex { $0.id == id } }.map { $0 > 0 } ?? false }
    var canMoveLater: Bool { selected.flatMap { id in project.clips.firstIndex { $0.id == id } }.map { $0 + 1 < project.clips.count } ?? false }
    private let store: TimelineProjectStore = {
        var name = "Viz60Timeline"
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-Viz60TimelineFixture") { name = "Viz60TimelineUITest" }
        #endif
        return TimelineProjectStore(directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(name, isDirectory: true))
    }()
    init() { busy = true; Task { await reopen(); busy = false } }
    private func reopen() async {
        guard FileManager.default.fileExists(atPath: store.metadata.path) else { return }
        do { let saved = try store.load(); try await install(saved, remember: false) }
        catch { self.error = error.localizedDescription }
    }
    private func install(_ next: TimelineProject, remember: Bool = true) async throws {
        guard !next.clips.isEmpty else { throw TimelineError.empty }
        let built = try await store.build(next)
        try store.save(next)
        if remember { history.append(project); redoHistory.removeAll() }
        player.pause(); player.replaceCurrentItem(with: AVPlayerItem(asset: built.asset)); project = next; output = nil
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
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("timeline-\(UUID().uuidString).mp4")
            do { try await session.export(to: url, as: .mp4); output = url }
            catch { try? FileManager.default.removeItem(at: url); throw error }
        } catch { self.error = error.localizedDescription }
    }
}
