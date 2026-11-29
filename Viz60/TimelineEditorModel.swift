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
    @Published private(set) var exporting = false
    @Published private(set) var exportInFlight = false
    @Published private(set) var exportProgress = 0.0
    @Published private(set) var importProgress = 0.0
#if DEBUG
    @Published private(set) var lastImportSeconds = 0.0
    @Published private(set) var lastExportSeconds = 0.0
    @Published private(set) var lastExportUsedOriginal = false
#endif
    private let exportLifecycle = ExportLifecycle()
    private var exportCancelled = false
    @Published private(set) var playhead = 0.0
    @Published private(set) var seekInProgress = false
    @Published private(set) var seekFailed = false
    @Published private(set) var isPlaying = false
    let stillPreview = TimelineStillPreview()
#if DEBUG
    @Published var seekStressStatus = "idle"
#endif
    private var observer: Any?
    private var rateObserver: AnyCancellable?
    private var previewObserver: AnyCancellable?
    private var resumeAfterScrubbing = false
    private var builtTimeline: TimelineResult?
    private var draftGeneration = 0
    private var draftTask: Task<Void, Never>?
    private struct OverlayContentKey: Equatable {
        let content: ProjectOverlay.Content
        let value: String
        let font: String?
        let weight: String?
        let color: String?
        let alignment: String?
        init(_ layer: ProjectOverlay) {
            content = layer.content; value = layer.value; font = layer.font
            weight = layer.weight; color = layer.color; alignment = layer.alignment
        }
    }
    private var overlayResources: [UUID: (OverlayContentKey, VisualOverlayResource)] = [:]
    private lazy var seekCoordinator = TimelineSeekCoordinator(seek: { [weak self] time, completion in
        guard let self, self.player.currentItem != nil else { completion(false); return }
        self.player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { finished in
            Task { @MainActor in completion(finished) }
        }
    }, activeChanged: { [weak self] active in self?.seekInProgress = active },
       settled: { [weak self] succeeded in
           guard let self else { return }
           self.seekFailed = !succeeded
           if succeeded {
               if self.player.rate == 0, !self.isScrubbing, self.stillPreview.state == .idle {
                   self.requestPausedPreview(at: self.playhead)
               }
               self.resumePlaybackIfReady()
           }
       })
    var isScrubbing = false
    func setScrubbing(_ active: Bool) {
        if active && !isScrubbing && player.rate != 0 {
            resumeAfterScrubbing = true
            player.pause()
        }
        isScrubbing = active
        if !active { resumePlaybackIfReady() }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-Viz60SeekTrace") { NSLog("VIZ60_SEEK scrubbing %d", active ? 1 : 0) }
#endif
    }
    let player = AVPlayer()
    private var history: [TimelineProject] = []
    private var redoHistory: [TimelineProject] = []
    var canUndo: Bool { history.last.map { !$0.clips.isEmpty } ?? false }
    var canRedo: Bool { !redoHistory.isEmpty }
    var timelineDuration: Double { project.clips.reduce(0) { $0 + $1.timelineDuration.seconds } }
    var outputFrameRate: Int { project.outputFrameRate == 60 ? 60 : 30 }
    var hasNonSDRMedia: Bool { project.clips.contains { $0.colorMode.map { $0 != .sdr } ?? false } }
    var hasHDRPhoto: Bool { project.clips.contains { $0.originalImage != nil && $0.colorMode == .hdr } }
    var hasNonSDRPhoto: Bool { project.clips.contains { $0.originalImage != nil && $0.colorMode.map { $0 != .sdr } == true } }
    var hasNonSDRVideo: Bool { project.clips.contains { $0.originalImage == nil && $0.colorMode.map { $0 != .sdr } == true } }
    var hasHDRVideo: Bool { project.clips.contains { $0.originalImage == nil && $0.colorMode == .hdr } }
    var usesNonSDRWorkingCopies: Bool { project.clips.count > 1 && hasNonSDRVideo }
    var canSplit: Bool {
        guard let selected, let index = project.clips.firstIndex(where: { $0.id == selected }) else { return false }
        let beginning = project.clips.prefix(index).reduce(0.0) { $0 + $1.timelineDuration.seconds }
        let offset = playhead - beginning
        let frame = 1.0 / 30.0
        return offset > frame && offset < project.clips[index].timelineDuration.seconds - frame
    }
    var canMoveEarlier: Bool { selected.flatMap { id in project.clips.firstIndex { $0.id == id } }.map { $0 > 0 } ?? false }
    var canMoveLater: Bool { selected.flatMap { id in project.clips.firstIndex { $0.id == id } }.map { $0 + 1 < project.clips.count } ?? false }
    func mediaURL(for clip: ProjectClip) -> URL { store.directory.appendingPathComponent(clip.filename) }
    func overlayURL(for overlay: ProjectOverlay) -> URL? {
        guard overlay.content == .image, !overlay.value.isEmpty else { return nil }
        return store.directory.appendingPathComponent(overlay.value)
    }
    private let store: TimelineProjectStore
    private let requiresExistingProject: Bool
    init(directory: URL? = nil, projectID: UUID? = nil) {
        store = TimelineProjectStore(directory: directory ?? Viz60Storage.directory("Viz60Timeline"))
        requiresExistingProject = projectID != nil
        if let projectID { project.id = projectID }
#if DEBUG
        if projectID == nil, let namespace = ProcessInfo.processInfo.environment[Viz60Storage.testKey], let id = UUID(uuidString: namespace) {
            project.id = id
        }
#endif
        previewObserver = stillPreview.$state.receive(on: DispatchQueue.main).sink { [weak self] state in
            if state == .failed { self?.resumeAfterScrubbing = false }
            self?.resumePlaybackIfReady()
        }
        rateObserver = player.publisher(for: \.rate).receive(on: DispatchQueue.main).sink { [weak self] rate in
            guard let self else { return }
            let wasPlaying = self.isPlaying
            self.isPlaying = rate != 0
            if rate != 0 {
                self.stillPreview.reset()
            } else if wasPlaying && !self.isScrubbing && !self.seekInProgress {
                // Playback clears the submitted still. Rebuild it from the
                // current item when playback pauses, rather than presenting a
                // blank paused surface or relying on an AVPlayerLayer frame.
                let position = self.player.currentTime().seconds
                if position.isFinite { self.requestPausedPreview(at: position) }
            }
        }
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 20), queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in if time.seconds.isFinite, let self, !self.isScrubbing, !self.seekInProgress { self.playhead = time.seconds } }
        }
        busy = true; Task { await reopen(); busy = false }
    }
    private func resumePlaybackIfReady() {
        guard resumeAfterScrubbing, !isScrubbing, !seekInProgress, !seekFailed,
              stillPreview.state == .submitted else { return }
        resumeAfterScrubbing = false
        player.play()
    }
    deinit { if let observer { player.removeTimeObserver(observer) } }
#if DEBUG
    func runSeekStress() async {
        seekStressStatus = "running"
        seekStressStatus = await TimelineSeekStressProbe.run(player: player) ? "passed" : "failed"
    }
#endif
    func seek(_ seconds: Double) {
        let clamped = max(0, min(seconds, timelineDuration)); playhead = clamped
        if seekFailed { seekFailed = false }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-Viz60SeekTrace") { NSLog("VIZ60_SEEK requested %.4f duration %.4f", clamped, timelineDuration) }
#endif
        let time = CMTime(seconds: clamped, preferredTimescale: 60000)
        seekCoordinator.request(time)
        if player.rate == 0 { requestPausedPreview(at: clamped) }
    }
    /// Refreshing the paused surface must not initiate a second AVPlayer seek:
    /// it would cancel an in-flight seek owned by a newer interaction.
    private func requestPausedPreview(at seconds: Double) {
        guard seconds.isFinite, player.rate == 0, let built = builtTimeline,
              let item = player.currentItem else { return }
        let clamped = max(0, min(seconds, timelineDuration))
        let time = CMTime(seconds: clamped, preferredTimescale: 60000)
        let lastInstant = CMTimeSubtract(built.duration, CMTime(value: 1, timescale: 60000))
        let frameTime = CMTimeMinimum(time, lastInstant)
        if let index = built.segments.firstIndex(where: { $0.timeRange.containsTime(frameTime) }),
           project.clips.indices.contains(index) {
            stillPreview.request(item: item, time: frameTime, segment: built.segments[index].timeRange,
                                 clip: project.clips[index].id, sourceURL: mediaURL(for: project.clips[index]),
                                 sourceStart: project.clips[index].start.time,
                                 isStill: project.clips[index].originalImage != nil,
                                 speed: project.clips[index].playbackRate, sourceDuration: project.clips[index].duration.time)
        }
    }
    func focusSelectedClip() {
        guard let selected, let index = project.clips.firstIndex(where: { $0.id == selected }) else { return }
        let start = project.clips.prefix(index).reduce(0.0) { $0 + $1.timelineDuration.seconds }
        let length = project.clips[index].timelineDuration.seconds
        guard length.isFinite, length > 0 else { return }
        if playhead < start || playhead >= start + length {
            seek(start + min(0.05, length / 2))
        }
    }
    private func reopen() async {
        guard FileManager.default.fileExists(atPath: store.metadata.path) else {
            if requiresExistingProject { error = "This project is missing and could not be opened." }
            return
        }
        do {
            let saved = try store.load()
            if saved.clips.isEmpty { project = saved }
            else { try await install(saved, remember: false) }
        }
        catch { self.error = error.localizedDescription }
    }
    private func install(_ next: TimelineProject, remember: Bool = true) async throws {
        try store.verifyTestOwnership(next.id)
        guard !next.clips.isEmpty else { throw TimelineError.empty }
        guard next.clips.allSatisfy({ $0.timelineDuration.isNumeric && CMTimeCompare($0.timelineDuration, .zero) > 0 }) else { throw TimelineError.invalidRange }
        let proposedDuration = next.clips.reduce(CMTime.zero) { CMTimeAdd($0, $1.timelineDuration) }
        for overlay in next.overlays ?? [] {
            guard overlay.start.time.isNumeric, overlay.duration.time.isNumeric,
                  CMTimeCompare(overlay.start.time, .zero) >= 0, CMTimeCompare(overlay.duration.time, .zero) > 0,
                  CMTimeCompare(CMTimeAdd(overlay.start.time, overlay.duration.time), proposedDuration) <= 0 else { throw TimelineError.overlayOutOfBounds }
        }
        draftGeneration += 1; draftTask?.cancel(); draftTask = nil
        var preparedProject = next
        var createdProxies: [URL] = []
        if preparedProject.clips.count > 1,
           preparedProject.clips.contains(where: { $0.originalImage == nil && $0.colorMode.map { $0 != .sdr } == true }) {
            do {
                for index in preparedProject.clips.indices {
                    let clip = preparedProject.clips[index]
                    guard clip.originalImage == nil, clip.colorMode.map({ $0 != .sdr }) == true,
                          clip.previewProxyFilename == nil else { continue }
                    let proxy = UUID().uuidString + ".mp4"
                    let proxyURL = store.directory.appendingPathComponent(proxy)
                    try await NonSDRVideoPreviewProxy.create(source: store.directory.appendingPathComponent(clip.filename), destination: proxyURL)
                    createdProxies.append(proxyURL)
                    preparedProject.clips[index].previewProxyFilename = proxy
                }
            } catch {
                createdProxies.forEach { try? FileManager.default.removeItem(at: $0) }
                throw error
            }
        }
        let built: TimelineResult
        do { built = try await store.build(preparedProject, usePlaybackProxies: true) }
        catch {
            createdProxies.forEach { try? FileManager.default.removeItem(at: $0) }
            throw error
        }
        let saved: TimelineProject
        do {
            let videoComposition = try await filteredComposition(for: preparedProject, built: built)
            var committed = preparedProject
            if committed.canvas == nil { committed.canvas = ProjectCanvas(built.canvas) }
            try store.save(committed)
            saved = committed
            if remember { history.append(project); redoHistory.removeAll() }
            let previousTime = playhead
            let item = AVPlayerItem(asset: built.asset)
            if next.clips.contains(where: { $0.playbackRate != 1 }) { item.audioTimePitchAlgorithm = .timeDomain }
            item.audioMix = built.audioMix
            item.videoComposition = videoComposition
            player.pause()
            resumeAfterScrubbing = false
            stillPreview.reset()
            seekCoordinator.invalidate()
            seekFailed = false
            player.currentItem?.cancelPendingSeeks()
            player.replaceCurrentItem(with: item); builtTimeline = built; project = saved; output = nil
            seek(previousTime)
        } catch {
            createdProxies.forEach { try? FileManager.default.removeItem(at: $0) }
            throw error
        }
    }
    private func filteredComposition(for project: TimelineProject, built: TimelineResult) async throws -> AVVideoComposition? {
        let hasEffects = project.clips.contains { $0.adjustments?.enabled == true || $0.filterName != nil || ( $0.transitionDuration ?? 0) > 0 }
        let framings = project.clips.map { $0.framing ?? ClipFraming() }
        guard framings.allSatisfy(\.isValid) else { throw TimelineError.invalidRange }
        guard (project.overlays ?? []).count <= 512 else { throw VisualOverlayResource.OverlayError.limits }
        let overlays = (project.overlays ?? []).filter { $0.visible ?? true }
        let activeIDs = Set(overlays.map(\.id))
        overlayResources = overlayResources.filter { activeIDs.contains($0.key) }
        let needsCustomCompositor = hasEffects || built.requiresCanvasComposition || framings.contains(where: { $0 != ClipFraming() }) || !overlays.isEmpty
        guard needsCustomCompositor else { return nil }
        guard built.sourceColorModes.allSatisfy({ $0 == .sdr }) else { throw TimelineError.unsupportedColorProcessing }
        let settings = project.clips.map { clip in
            let adjustment = clip.adjustments ?? ClipAdjustments()
            return VideoEffectSettings(
                brightness: adjustment.enabled ? adjustment.brightness : 0,
                contrast: adjustment.enabled ? adjustment.contrast : 1,
                saturation: adjustment.enabled ? adjustment.saturation : 1,
                filterName: clip.filterName,
                lutIntensity: Float(clip.filterIntensity ?? 1)
            )
        }
        let resources = try overlays.map { layer -> VisualOverlayResource in
            let key = OverlayContentKey(layer)
            if let cached = overlayResources[layer.id], cached.0 == key {
                return try cached.1.withLayer(layer)
            }
            let resource = try VisualOverlayResource(layer, directory: store.directory)
            overlayResources[layer.id] = (key, resource)
            return resource
        }
        return try await VideoEffects().timelineComposition(built, settings: settings, framings: framings, overlays: resources)
    }
    func overlayAspect(_ layer: ProjectOverlay) -> CGFloat? {
        guard let cached = overlayResources[layer.id], cached.0 == OverlayContentKey(layer),
              let image = try? cached.1.image(at: layer.start.time), image.size.width > 0, image.size.height > 0 else { return nil }
        return image.size.height / image.size.width
    }
    /// A draft changes only presentation. The stored project and history are untouched.
    func previewAdjustments(_ id: UUID, _ adjustments: ClipAdjustments) {
        guard !busy, let index = project.clips.firstIndex(where: { $0.id == id }),
              let built = builtTimeline, let item = player.currentItem else { return }
        var snapshot = project
        snapshot.clips[index].adjustments = adjustments
        draftGeneration += 1
        let generation = draftGeneration
        draftTask?.cancel()
        draftTask = Task {
            do {
                let composition = try await filteredComposition(for: snapshot, built: built)
                guard !Task.isCancelled, generation == draftGeneration, player.currentItem === item else { return }
                item.videoComposition = composition
                if player.rate == 0 {
                    // A draft refresh must not replace a newer requested time
                    // with the player's potentially older observed time.
                    seek(playhead)
                }
            } catch {
                if !Task.isCancelled, generation == draftGeneration { self.error = error.localizedDescription }
            }
        }
    }
    /// Reuses the production composition for an uncommitted framing draft.
    func previewFraming(_ id: UUID, _ framing: ClipFraming) {
        guard !busy, framing.isValid, let index = project.clips.firstIndex(where: { $0.id == id }),
              let built = builtTimeline, let item = player.currentItem else { return }
        var snapshot = project
        snapshot.clips[index].framing = framing
        draftGeneration += 1
        let generation = draftGeneration
        draftTask?.cancel()
        draftTask = Task {
            do {
                let composition = try await filteredComposition(for: snapshot, built: built)
                guard !Task.isCancelled, generation == draftGeneration, player.currentItem === item else { return }
                item.videoComposition = composition
                if player.rate == 0 { seek(playhead) }
            } catch {
                if !Task.isCancelled, generation == draftGeneration { self.error = error.localizedDescription }
            }
        }
    }
    func discardFramingDraft(_ id: UUID) {
        guard let clip = project.clips.first(where: { $0.id == id }) else { return }
        previewFraming(id, clip.framing ?? ClipFraming())
    }
    func discardAdjustmentDraft(_ id: UUID) {
        guard let clip = project.clips.first(where: { $0.id == id }) else { return }
        previewAdjustments(id, clip.adjustments ?? ClipAdjustments())
    }
    /// Preview an overlay transform without modifying saved state or history.
    func previewOverlayDraft(_ layer: ProjectOverlay) {
        guard !busy else { return }
        var snapshot = project
        var layers = snapshot.overlays ?? []
        // Clearing a text field is a valid intermediate edit. Hide only this
        // draft until text exists again; never send an empty string to the
        // renderer or interrupt typing with an Invalid overlay alert.
        var previewLayer = layer
        if layer.content == .text, layer.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            previewLayer.visible = false
        }
        if let index = layers.firstIndex(where: { $0.id == layer.id }) {
            layers[index] = previewLayer
        } else {
            guard layers.count < 512 else { return }
            layers.append(previewLayer)
        }
        snapshot.overlays = layers
        previewOverlaySnapshot(snapshot)
    }
    /// Discard a sheet draft without changing the project or undo history.
    func discardOverlayDraft() {
        guard !busy else { return }
        previewOverlaySnapshot(project)
    }
    private func previewOverlaySnapshot(_ snapshot: TimelineProject) {
        guard let built = builtTimeline, let item = player.currentItem else { return }
        draftGeneration += 1
        let generation = draftGeneration
        draftTask?.cancel()
        draftTask = Task {
            do {
                let composition = try await filteredComposition(for: snapshot, built: built)
                guard !Task.isCancelled, generation == draftGeneration, player.currentItem === item else { return }
                item.videoComposition = composition
                if player.rate == 0 { seek(playhead) }
            } catch {
                if !Task.isCancelled, generation == draftGeneration { self.error = error.localizedDescription }
            }
        }
    }
    func setCanvasAspect(width: Double, height: Double) async {
        guard !busy, let canvas = project.canvas, width > 0, height > 0 else { return }
        let longSide = max(canvas.width, canvas.height)
        guard longSide.isFinite, longSide >= 2 else { return }
        func even(_ value: Double) -> Double { max(2, (value / 2).rounded() * 2) }
        let scale = longSide / max(width, height)
        let size = CGSize(width: even(width * scale), height: even(height * scale))
        guard canvas.size != size else { return }
        var next = project; next.canvas = ProjectCanvas(size)
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setCanvasResolution(longSide: Double) async {
        guard longSide.isFinite, (720...3840).contains(longSide), let canvas = project.canvas,
              max(canvas.width, canvas.height) > 0 else { return }
        let scale = longSide / max(canvas.width, canvas.height)
        func even(_ value: Double) -> Double { max(2, (value / 2).rounded() * 2) }
        let size = CGSize(width: even(canvas.width * scale), height: even(canvas.height * scale))
        guard size != canvas.size else { return }
        var next = project; next.canvas = ProjectCanvas(size)
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setOutputResolution(longSide: Double) {
        guard !busy else { return }
        Task { await setCanvasResolution(longSide: longSide) }
    }
    func setOutputFrameRate(_ rate: Int) {
        guard !busy, [30, 60].contains(rate), outputFrameRate != rate else { return }
        var next = project
        next.outputFrameRate = rate
        do { try store.save(next); project = next }
        catch { self.error = error.localizedDescription }
    }
    func setAdjustments(_ id: UUID, _ adjustments: ClipAdjustments, applyToAll: Bool = false) async {
        guard !busy, let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        let targets = applyToAll ? Array(project.clips.indices) : [index]
        guard targets.contains(where: { project.clips[$0].adjustments != adjustments }) else { return }
        busy = true; defer { busy = false }
        var next = project
        for target in targets { next.clips[target].adjustments = adjustments }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setFilter(_ id: UUID, filter: VizFilmFilter, intensity: Double, applyToAll: Bool = false) async {
        guard !busy, (0...1).contains(intensity),
              let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        var next = project
        let targets = applyToAll ? Array(project.clips.indices) : [index]
        for target in targets {
            next.clips[target].filterName = filter == .original ? nil : filter.rawValue
            next.clips[target].filterIntensity = filter == .original ? nil : intensity
        }
        guard next != project else { return }
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setTransitionDuration(_ id: UUID, duration: Double) async {
        guard !busy, duration.isFinite, (0...0.8).contains(duration),
              let index = project.clips.firstIndex(where: { $0.id == id }),
              project.clips[index].originalImage == nil,
              let built = builtTimeline,
              built.sourceColorModes.allSatisfy({ $0 == .sdr }) else { return }
        let safeDuration = min(duration, project.clips[index].timelineDuration.seconds / 2)
        let value: Double? = safeDuration > 0 ? safeDuration : nil
        guard project.clips[index].transitionDuration != value else { return }
        var next = project
        next.clips[index].transitionDuration = value
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setFraming(_ id: UUID, _ framing: ClipFraming) async {
        guard !busy, framing.isValid, let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        guard (project.clips[index].framing ?? ClipFraming()) != framing else { discardFramingDraft(id); return }
        busy = true; defer { busy = false }
        var next = project; next.clips[index].framing = framing
        do { try await install(next) } catch { self.error = error.localizedDescription; busy = false; discardFramingDraft(id) }
    }
    func setSpeed(_ id: UUID, _ speed: Double) async {
        guard !busy, speed.isFinite, (0.1...10).contains(speed),
              let index = project.clips.firstIndex(where: { $0.id == id }), project.clips[index].originalImage == nil else { return }
        guard abs(project.clips[index].playbackRate - speed) > 0.0001 else { return }
        var next = project; next.clips[index].speed = speed
        guard next.clips[index].timelineDuration.seconds >= 0.1 else { error = "The resulting clip must be at least 0.1 seconds long."; return }
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setOverlay(_ overlay: ProjectOverlay) async {
        guard !busy, !project.clips.isEmpty else { return }
        let total = project.clips.reduce(CMTime.zero) { CMTimeAdd($0, $1.timelineDuration) }
        guard overlay.start.time.isNumeric, overlay.duration.time.isNumeric,
              CMTimeCompare(overlay.start.time, .zero) >= 0, CMTimeCompare(overlay.duration.time, .zero) > 0,
              CMTimeCompare(CMTimeAdd(overlay.start.time, overlay.duration.time), total) <= 0 else {
            error = "The overlay must fit within the timeline."; return
        }
        var next = project
        var layers = next.overlays ?? []
        if let index = layers.firstIndex(where: { $0.id == overlay.id }) { layers[index] = overlay }
        else {
            guard layers.filter({ $0.captionGroup == nil }).count < 16 else { error = "A project can contain at most 16 visual overlays."; return }
            layers.append(overlay)
        }
        next.overlays = layers
        guard next != project else { return }
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func removeOverlay(_ id: UUID) async {
        guard !busy, var layers = project.overlays, layers.contains(where: { $0.id == id }) else { return }
        layers.removeAll { $0.id == id }
        var next = project; next.overlays = layers.isEmpty ? nil : layers
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func duplicateOverlay(_ id: UUID) async {
        guard let original = project.overlays?.first(where: { $0.id == id }) else { return }
        var copy = original; copy.id = UUID()
        await setOverlay(copy)
    }
    func moveOverlay(_ id: UUID, by delta: Int) async {
        guard !busy, var layers = project.overlays, let index = layers.firstIndex(where: { $0.id == id }) else { return }
        let target = index + delta
        guard layers.indices.contains(target) else { return }
        layers.swapAt(index, target)
        var next = project; next.overlays = layers
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func shiftOverlayTime(_ id: UUID, delta: Double) async {
        guard !busy, delta.isFinite, let original = project.overlays?.first(where: { $0.id == id }) else { return }
        let duration = original.duration.time.seconds
        let position = max(0, min(timelineDuration - duration, original.start.time.seconds + delta))
        var next = original; next.start = ProjectTime(CMTime(seconds: position, preferredTimescale: 60000))
        await setOverlay(next)
    }
    func trimOverlayTime(_ id: UUID, startEdge: Bool, delta: Double) async {
        guard !busy, delta.isFinite, let original = project.overlays?.first(where: { $0.id == id }) else { return }
        let start = original.start.time.seconds, length = original.duration.time.seconds
        var next = original
        if startEdge {
            let shift = max(-start, min(length - 0.1, delta))
            next.start = ProjectTime(CMTime(seconds: start + shift, preferredTimescale: 60000))
            next.duration = ProjectTime(CMTime(seconds: length - shift, preferredTimescale: 60000))
            if original.content == .image {
                let offset = (original.sourceOffset?.time ?? .zero).seconds + shift
                next.sourceOffset = ProjectTime(CMTime(seconds: offset, preferredTimescale: 60000))
            }
        } else {
            next.duration = ProjectTime(CMTime(seconds: max(0.1, min(timelineDuration - start, length + delta)), preferredTimescale: 60000))
        }
        await setOverlay(next)
    }
    func importOverlay(_ result: Result<URL, Error>) async {
        guard !busy, timelineDuration > 0 else { return }
        guard (project.overlays ?? []).filter({ $0.captionGroup == nil }).count < 16 else { error = "A project can contain at most 16 visual overlays."; return }
        busy = true; defer { busy = false }
        var copied: String?
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let store = self.store
            let name = try await Task.detached { try store.copyMedia(url) }.value
            copied = name
            try Task.checkCancellation()
            let length = min(3, timelineDuration)
            let overlay = ProjectOverlay(id: UUID(), content: .image, value: name, start: ProjectTime(.zero), duration: ProjectTime(CMTime(seconds: length, preferredTimescale: 60000)))
            var next = project; next.overlays = (next.overlays ?? []) + [overlay]
            try await install(next)
        } catch {
            if let copied {
                let saved = try? store.load()
                if !FileManager.default.fileExists(atPath: store.metadata.path) || (saved != nil && !(saved?.overlays ?? []).contains(where: { $0.content == .image && $0.value == copied })) {
                    try? FileManager.default.removeItem(at: store.directory.appendingPathComponent(copied))
                }
            }
            if !(error is CancellationError) && (error as NSError).code != NSUserCancelledError { self.error = error.localizedDescription }
        }
    }
    func setCaptionCues(_ cues: [CaptionCue], group: UUID, translatedText: [UUID: String] = [:]) async {
        guard !busy, !cues.isEmpty, cues.count <= 512 else { return }
        let overlays = cues.compactMap { cue -> ProjectOverlay? in
            let start = max(0, min(max(0, timelineDuration - 0.08), cue.start))
            let end = min(timelineDuration, max(start + 0.08, cue.end))
            guard end > start else { return nil }
            return ProjectOverlay(id: cue.id, content: .text,
                value: translatedText[cue.id] ?? cue.text,
                start: ProjectTime(CMTime(seconds: start, preferredTimescale: 60000)),
                duration: ProjectTime(CMTime(seconds: end - start, preferredTimescale: 60000)),
                x: 0.5, y: 0.84, width: 0.84, font: "system", weight: "semibold",
                color: "white", alignment: "center", textScale: 0.82, captionGroup: group)
        }
        guard !overlays.isEmpty else { error = "No usable caption timings were returned."; return }
        var next = project
        next.overlays = (next.overlays ?? []).filter { $0.captionGroup == nil } + overlays
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func add(_ result: Result<URL, Error>, audio: Bool, audioStart: Double? = nil, adoptStagedFile: Bool = false, audioAttribution: SoundAttribution? = nil) async {
        guard !busy else { return }; busy = true; defer { busy = false }
        importProgress = 0
#if DEBUG
        let importStarted = Date()
        defer { lastImportSeconds = Date().timeIntervalSince(importStarted) }
#endif
        var copiedName: String?
        do {
            let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
            let store = self.store
            let name = try await Task.detached {
                adoptStagedFile ? try store.adoptMedia(url) : try store.copyMedia(url)
            }.value
            copiedName = name
            importProgress = 0.45
            try Task.checkCancellation()
            let asset = AVURLAsset(url: store.directory.appendingPathComponent(name))
            let duration = try await asset.load(.duration)
            guard duration.isNumeric && duration.seconds > 0 else { throw TimelineError.invalidRange }
            importProgress = 0.65
            var next = project
            if audio {
                let timelineDuration = next.clips.reduce(CMTime.zero) { CMTimeAdd($0, $1.timelineDuration) }
                let position = CMTime(seconds: max(0, audioStart ?? 0.5), preferredTimescale: 600)
                let maxDuration = CMTimeSubtract(timelineDuration, position)
                guard CMTimeCompare(maxDuration, .zero) > 0 else { throw TimelineError.invalidRange }
                next.audio.append(ProjectAudio(id: UUID(), filename: name, sourceStart: ProjectTime(.zero), duration: ProjectTime(CMTimeMinimum(duration, maxDuration)), timelineStart: ProjectTime(position), attribution: audioAttribution))
            } else {
                let track = try await asset.loadTracks(withMediaType: .video).first
                guard let track else { throw TimelineError.missingVideo }
                let colorMode = try await MediaColorPolicy.mode(track)
                var clip = ProjectClip(id: UUID(), filename: name, start: ProjectTime(.zero), duration: ProjectTime(duration), colorMode: colorMode)
                next.clips.append(clip)
            }
            try await install(next)
            importProgress = 1
        } catch {
            if let copiedName {
                // Never remove a file that might have been committed to metadata.
                let metadataExists = FileManager.default.fileExists(atPath: store.metadata.path)
                let saved = try? store.load()
                let referenced = saved.map { $0.clips.contains { $0.filename == copiedName || $0.originalImage == copiedName || $0.previewProxyFilename == copiedName } || $0.audio.contains { $0.filename == copiedName } }
                let safeToRemove = !metadataExists || referenced == false
                if safeToRemove { try? FileManager.default.removeItem(at: store.directory.appendingPathComponent(copiedName)) }
            }
            if !(error is CancellationError) && (error as NSError).code != NSUserCancelledError { self.error = error.localizedDescription }
        }
    }
    func addPhoto(_ url: URL) async {
        guard !busy else { return }; busy = true; defer { busy = false }
        importProgress = 0
        var created: [String] = []
        do {
            let store = self.store
            let original = try await Task.detached { try store.copyMedia(url) }.value
            created.append(original)
            importProgress = 0.35
            try Task.checkCancellation()
            let proxy = UUID().uuidString + ".mp4"
            created.append(proxy)
            let colorMode = try await StillPhotoProxy.create(image: store.directory.appendingPathComponent(original), destination: store.directory.appendingPathComponent(proxy))
            try Task.checkCancellation()
            var next = project
            next.clips.append(ProjectClip(id: UUID(), filename: proxy, start: ProjectTime(.zero), duration: ProjectTime(CMTime(seconds: 3, preferredTimescale: 600)), originalImage: original, colorMode: colorMode))
            try await install(next)
            importProgress = 1
        } catch {
            let metadataExists = FileManager.default.fileExists(atPath: store.metadata.path)
            let saved = try? store.load()
            if !metadataExists || saved != nil {
                for filename in created where saved?.clips.contains(where: { $0.filename == filename || $0.originalImage == filename }) != true {
                    try? FileManager.default.removeItem(at: store.directory.appendingPathComponent(filename))
                }
            }
            if !(error is CancellationError) { self.error = error.localizedDescription }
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
    func duplicateSelected() async {
        guard !busy, let selected, let index = project.clips.firstIndex(where: { $0.id == selected }) else { return }
        var next = project
        var duplicate = next.clips[index]
        duplicate.id = UUID()
        next.clips.insert(duplicate, at: index + 1)
        busy = true; defer { busy = false }
        do { try await install(next); self.selected = duplicate.id } catch { self.error = error.localizedDescription }
    }
    func changePhotoDuration(_ id: UUID, delta: Double) async {
        guard !busy, delta.isFinite, let index = project.clips.firstIndex(where: { $0.id == id }), project.clips[index].originalImage != nil else { return }
        let clip = project.clips[index]
        let duration = min(30, max(0.1, clip.duration.time.seconds + delta))
        guard abs(duration - clip.duration.time.seconds) > 0.001 else { return }
        var next = project
        next.clips[index].duration = ProjectTime(CMTime(seconds: duration, preferredTimescale: 60000))
        busy = true; defer { busy = false }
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
        let minimum = 0.1 * original.playbackRate
        busy = true; defer { busy = false }
        let asset = AVURLAsset(url: store.directory.appendingPathComponent(original.filename))
        let length: CMTime
        do { length = original.originalImage == nil ? try await asset.load(.duration) : CMTime(seconds: 30, preferredTimescale: 600) }
        catch { self.error = error.localizedDescription; return }
        let available = max(0, length.seconds - original.start.time.seconds - original.duration.time.seconds)
        let sourceDelta = delta * original.playbackRate
        let actual = startEdge ? min(max(sourceDelta, -original.start.time.seconds), original.duration.time.seconds - minimum)
                               : min(max(sourceDelta, minimum - original.duration.time.seconds), available)
        guard abs(actual) > 0.001 else { return }
        var next = project
        let shift = CMTime(seconds: actual, preferredTimescale: 60000)
        if startEdge {
            next.clips[index].start = ProjectTime(CMTimeAdd(original.start.time, shift))
            next.clips[index].duration = ProjectTime(CMTimeSubtract(original.duration.time, shift))
        } else { next.clips[index].duration = ProjectTime(CMTimeAdd(original.duration.time, shift)) }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    /// Commits both trim edges together as one undoable project edit.
    /// Offsets are timeline seconds removed from the current clip, not source seconds.
    func trimPrecisely(_ id: UUID, leading: Double, trailing: Double) async {
        guard !busy, leading.isFinite, trailing.isFinite, leading >= 0, trailing >= 0,
              let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        let clip = project.clips[index]
        guard leading + trailing <= clip.timelineDuration.seconds - 0.1 + 0.000001,
              leading + trailing > 0.000001 else { return }
        let startShift = CMTime(seconds: leading * clip.playbackRate, preferredTimescale: 60000)
        let endShift = CMTime(seconds: trailing * clip.playbackRate, preferredTimescale: 60000)
        var next = project
        next.clips[index].start = ProjectTime(CMTimeAdd(clip.start.time, startShift))
        next.clips[index].duration = ProjectTime(CMTimeSubtract(clip.duration.time, CMTimeAdd(startShift, endShift)))
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func setAudioMix(_ id: UUID, mix: AudioClipMix) async {
        guard !busy, mix.volume.isFinite, (0...1).contains(mix.volume), mix.fadeIn.isFinite, mix.fadeOut.isFinite,
              mix.fadeIn >= 0, mix.fadeOut >= 0, let index = project.audio.firstIndex(where: { $0.id == id }) else { return }
        var next = project
        let half = next.audio[index].duration.time.seconds / 2
        var normalized = mix
        normalized.fadeIn = min(mix.fadeIn, half)
        normalized.fadeOut = min(mix.fadeOut, half)
        next.audio[index].mix = normalized
        guard next != project else { return }
        busy = true; defer { busy = false }
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func deleteAudio(_ id: UUID) async {
        guard !busy, let index = project.audio.firstIndex(where: { $0.id == id }) else { return }
        var next = project
        next.audio.remove(at: index)
        busy = true; defer { busy = false }
        // Keep imported media on disk: undo or an existing saved revision can
        // still reference it after this edit.
        do { try await install(next) } catch { self.error = error.localizedDescription }
    }
    func sourceHasAudio(_ id: UUID) async -> Bool {
        guard let clip = project.clips.first(where: { $0.id == id }), clip.originalImage == nil else { return false }
        do {
            let tracks = try await AVURLAsset(url: store.directory.appendingPathComponent(clip.filename)).loadTracks(withMediaType: .audio)
            return !tracks.isEmpty && project.clips.contains(where: { $0.id == id })
        } catch { self.error = error.localizedDescription; return false }
    }
    func setSourceAudioMix(_ id: UUID, mix: AudioClipMix) async {
        guard !busy, mix.volume.isFinite, (0...1).contains(mix.volume), mix.fadeIn.isFinite, mix.fadeOut.isFinite,
              mix.fadeIn >= 0, mix.fadeOut >= 0, let index = project.clips.firstIndex(where: { $0.id == id }) else { return }
        var next = project
        let half = next.clips[index].timelineDuration.seconds / 2
        var normalized = mix
        normalized.fadeIn = min(mix.fadeIn, half)
        normalized.fadeOut = min(mix.fadeOut, half)
        next.clips[index].sourceAudioMix = normalized
        guard next != project else { return }
        busy = true; defer { busy = false }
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
        let beginning = project.clips.prefix(index).reduce(0.0) { $0 + $1.timelineDuration.seconds }
        let timelineOffset = CMTime(seconds: playhead - beginning, preferredTimescale: 60000)
        let old = project.clips[index]
        let offset = CMTimeMultiplyByFloat64(timelineOffset, multiplier: old.playbackRate)
        let remaining = CMTimeSubtract(old.duration.time, offset)
        if let mix = old.sourceAudioMix {
            // The current mix representation anchors fades to each segment.
            // It cannot represent a split through a fade without changing its
            // envelope. Reject that edit rather than silently changing audio.
            let half = old.timelineDuration.seconds / 2
            let fadeIn = min(mix.fadeIn, half), fadeOut = min(mix.fadeOut, half)
            let tick = 1.0 / 60000.0
            guard timelineOffset.seconds + tick >= 2 * fadeIn, CMTimeMultiplyByFloat64(remaining, multiplier: 1 / old.playbackRate).seconds + tick >= 2 * fadeOut else {
                error = "This split would change an audio fade. Shorten the fade or choose another split point."
                return
            }
        }
        var next = project
        next.clips[index].duration = ProjectTime(offset)
        // Preserve every clip setting when splitting; only identity and source
        // range differ in the new segment.
        var second = old
        second.id = UUID()
        second.start = ProjectTime(CMTimeAdd(old.start.time, offset))
        second.duration = ProjectTime(remaining)
        if let mix = old.sourceAudioMix {
            var firstMix = mix; firstMix.fadeOut = 0
            var secondMix = mix; secondMix.fadeIn = 0
            next.clips[index].sourceAudioMix = firstMix
            second.sourceAudioMix = secondMix
        }
        next.clips.insert(second, at: index + 1)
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
        guard !busy, !project.clips.isEmpty else { return }
        if usesNonSDRWorkingCopies {
            error = "The imported HDR original is retained, but this mixed timeline uses an SDR working copy. HDR export is not supported for this edit yet."
            return
        }
        if hasNonSDRPhoto {
            error = hasHDRPhoto
                ? "This HDR photo is safely imported with its original gain map. The current timeline preview uses an SDR proxy, so export is disabled to avoid silently reducing the photo’s dynamic range."
                : "This wide-color photo is safely imported with its original color profile. The current timeline preview uses an SDR proxy, so export is disabled to avoid silently reducing its color range."
            return
        }
        busy = true; exporting = true; exportCancelled = false; output = nil
        player.pause()
        exportProgress = 0
#if DEBUG
        let exportStarted = Date()
        lastExportUsedOriginal = false
        defer { lastExportSeconds = Date().timeIntervalSince(exportStarted) }
#endif
        defer { busy = false; exporting = false }
        do {
            if let source = OriginalVideoExport.source(project: project, directory: store.directory),
               let canvas = project.canvas?.size,
               try await OriginalVideoExport.canCopy(source: source, duration: project.clips[0].duration.time, canvas: canvas, fps: outputFrameRate) {
                guard !exportCancelled else { return }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("timeline-\(UUID().uuidString)").appendingPathExtension(source.pathExtension.lowercased())
                exportInFlight = true
                let success = await exportLifecycle.run(operation: OriginalCopyExportOperation(source: source), destination: url)
                exportInFlight = false
                if success && !exportCancelled {
                    exportProgress = 1
#if DEBUG
                    lastExportUsedOriginal = true
#endif
                    output = url
                } else if success { try? FileManager.default.removeItem(at: url) }
                else if case .failed(let message) = exportLifecycle.state { error = message }
                return
            }
            let built = try await store.build(project)
            let colorPreservingVideo = built.sourceColorModes.contains(where: { $0 != .sdr })
            let highResolution60 = outputFrameRate == 60 && max(built.canvas.width, built.canvas.height) > 1920
            let preset = colorPreservingVideo ? AVAssetExportPresetHEVCHighestQuality : AVAssetExportPresetHighestQuality
            guard let session = AVAssetExportSession(asset: built.asset, presetName: preset) else { throw TimelineError.missingVideo }
            if project.clips.contains(where: { $0.playbackRate != 1 }) { session.audioTimePitchAlgorithm = .timeDomain }
            session.audioMix = built.audioMix
            if let base = try await filteredComposition(for: project, built: built) {
                guard let outputComposition = base.mutableCopy() as? AVMutableVideoComposition else { throw TimelineError.missingVideo }
                outputComposition.frameDuration = CMTime(value: 1, timescale: Int32(outputFrameRate))
                outputComposition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
                session.videoComposition = outputComposition
            } else {
                let outputComposition = try await AVMutableVideoComposition.videoComposition(withPropertiesOf: built.asset)
                outputComposition.renderSize = built.canvas
                outputComposition.frameDuration = CMTime(value: 1, timescale: Int32(outputFrameRate))
                outputComposition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
                session.videoComposition = outputComposition
            }
            guard !exportCancelled else { return }
            let outputType: AVFileType = colorPreservingVideo && session.supportedFileTypes.contains(.mov) ? .mov : .mp4
            session.outputFileType = outputType
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("timeline-\(UUID().uuidString).\(outputType == .mov ? "mov" : "mp4")")
            exportInFlight = true
            let progressChanged: @MainActor (Double) -> Void = { [weak self] progress in
                self?.exportProgress = max(self?.exportProgress ?? 0, min(1, max(0, progress)))
            }
            let operation: ExportOperation
            if highResolution60 && !colorPreservingVideo, let composition = session.videoComposition {
                operation = SDRVideoExportOperation(asset: built.asset, composition: composition,
                    audioMix: built.audioMix, fps: outputFrameRate, progress: progressChanged)
            } else {
                operation = AVExportOperation(session: session, fileType: outputType, progress: progressChanged)
            }
            let success = await exportLifecycle.run(operation: operation, destination: url)
            exportInFlight = false
            if success && !exportCancelled {
                do {
                    let exported = AVURLAsset(url: url)
                    guard let video = try await exported.loadTracks(withMediaType: .video).first else { throw TimelineError.missingVideo }
                    let size = try await video.load(.naturalSize)
                    let fps = try await video.load(.nominalFrameRate)
                    guard size == built.canvas, abs(Double(fps) - Double(outputFrameRate)) < 0.01 else { throw TimelineError.exportSettingsMismatch }
                } catch {
                    try? FileManager.default.removeItem(at: url)
                    throw error
                }
#if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-Viz60CapturePreviewParity") {
                    await TimelinePreviewProbe.capture(player: player, export: url)
                }
#endif
                if exportCancelled { try? FileManager.default.removeItem(at: url) }
                else { output = url }
            } else if success {
                try? FileManager.default.removeItem(at: url)
            } else if case .failed(let message) = exportLifecycle.state {
                error = message
            }
        } catch { if !exportCancelled { self.error = error.localizedDescription } }
    }
    func cancelExport() {
        guard exporting else { return }
        exportCancelled = true
        exportLifecycle.cancel()
    }
}
