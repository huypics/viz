import AVFoundation
import Photos
import SwiftUI
import ImageIO
import DotLottie
#if DEBUG
import os
private let vizPerformanceLog = OSLog(subsystem: "studio.viz.videoeditor", category: "Performance")
#endif

@MainActor @Observable final class EditorModel {
    var project: VideoProject
    var player = AVPlayer()
    var playhead = 0.0
    var isPlaying = false
    // A direct timeline gesture owns the playhead until scrolling/deceleration ends.
    var timelineScrubbing = false
    var previewReady = false
    var isExporting = false
    var exportProgress: Float = 0
    var exportURL: URL?
    var didSaveToPhotos = false
    var errorMessage: String?
    var before = false
    var sourceFrameRate: Double?
    var sourceHasHDR = false
    var sourceAspectRatio = 9.0 / 16.0
    var sourceShortSide = 0.0
    var displayAspectRatio: Double {
        if project.mainTrack == nil && project.crop != nil { return sourceAspectRatio }
        let quarter = (project.effectiveRotationDegrees / 90).rounded()
        let swapsAxes = abs(project.effectiveRotationDegrees / 90 - quarter) < 0.0001 && abs(Int(quarter)) % 2 == 1
        return swapsAxes ? 1 / max(0.01, sourceAspectRatio) : sourceAspectRatio
    }
    var thumbnail: UIImage?
    var thumbnailData: Data?
    var timelineFrames: [UIImage] = []
    var clipFrames: [UUID: UIImage] = [:]
    var clipStripFrames: [UUID: [UIImage]] = [:]
    private var asset: AVURLAsset
    private var observer: Any?
    private var seekInFlight = false
    private var pendingSeek: CMTime?
#if DEBUG
    @ObservationIgnored private(set) var debugSeekRequests = 0
    @ObservationIgnored private(set) var debugSeekSubmissions = 0
    @ObservationIgnored private(set) var debugSeekCompletions = 0
    @ObservationIgnored private(set) var debugRebuilds = 0
    @ObservationIgnored private(set) var debugThumbnailPasses = 0
    @ObservationIgnored private(set) var debugThumbnailFrames = 0
    @ObservationIgnored private(set) var debugThumbnailMilliseconds = 0.0
    @ObservationIgnored private(set) var debugScrollUpdates = 0
    @ObservationIgnored private(set) var debugDistinctSeekTicks = 0
    @ObservationIgnored private(set) var debugDistinctThirtyHzBins = 0
    @ObservationIgnored private(set) var debugOverwrittenPendingSeeks = 0
    @ObservationIgnored private var debugLastSeekTick: CMTime?
    @ObservationIgnored private var debugLastThirtyHzBin: Int64?
    @ObservationIgnored private var debugItemGeneration: UInt64 = 0
    @ObservationIgnored private(set) var debugStaleSeekCompletions = 0
    private func debugItemWillReplace() {
        debugItemGeneration &+= 1
        os_signpost(.event, log: vizPerformanceLog, name: "Player item replaced", "generation=%{public}llu", debugItemGeneration)
    }
    func noteScrollGeometryUpdate() { debugScrollUpdates += 1 }
#endif
    private var exportSession: AVAssetExportSession?
    private var exportWasCancelled = false
    private var thumbnailTask: Task<Void, Never>?
    private var thumbnailDebounceTask: Task<Void, Never>?
    private var thumbnailWorker: Task<[Data], Never>?
    private var rebuildTask: Task<Void, Never>?
    private var playerBuildTask: Task<Void, Never>?
    private var undoStack: [VideoProject] = []
    private var redoStack: [VideoProject] = []
    private var lastEditKey: String?
    private var lastEditAt = Date.distantPast
    private var interactiveBaseline: VideoProject?
    private var sheetBaseline: VideoProject?
    private var sheetDraftID: UUID?
    var pendingSheetAudio = 0
    private var sheetPlayhead = 0.0
    private var sheetBefore = false

    init(project: VideoProject) {
        self.project = project
        self.asset = AVURLAsset(url: ProjectStore.mediaURL(for: project))
        if !FileManager.default.fileExists(atPath: ProjectStore.mediaURL(for: project).path) {
            errorMessage = "The source video is missing. Reimport the clip to continue."
        } else {
            Task {
                if let track = try? await asset.loadTracks(withMediaType: .video).first {
                    if let size = try? await track.load(.naturalSize),
                       let transform = try? await track.load(.preferredTransform) {
                        let displayed = size.applying(transform)
                        if abs(displayed.height) > 1 { sourceAspectRatio = abs(displayed.width / displayed.height) }
                        sourceShortSide = min(abs(displayed.width), abs(displayed.height))
                    }
                    sourceFrameRate = Double((try? await track.load(.nominalFrameRate)) ?? 0)
                    if let descriptions = try? await track.load(.formatDescriptions) {
                        sourceHasHDR = descriptions.contains { description in
                            let extensions = CMFormatDescriptionGetExtensions(description) as NSDictionary? ?? [:]
                            let transfer = String(describing: extensions[kCVImageBufferTransferFunctionKey] ?? "")
                            return transfer.contains("2100") || transfer.contains("PQ")
                        }
                    }
                }
            }
            rebuildPlayer()
            makeThumbnail()
        }
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    func change(_ edit: (inout VideoProject) -> Void) {
        let previous = project
        edit(&project)
        guard previous != project else { return }
        if sheetBaseline != nil {
            schedulePlayerRebuild()
            return
        }
        project.lastEditedAt = .now
        let key = changedKey(from: previous, to: project)
        let now = Date()
        if key != lastEditKey || now.timeIntervalSince(lastEditAt) > 0.75 { undoStack.append(previous) }
        lastEditKey = key
        lastEditAt = now
        redoStack.removeAll()
        persist()
        schedulePlayerRebuild()
        if thumbnailsChanged(from: previous, to: project) { scheduleThumbnails() }
    }

    func beginSheetDraft() {
        guard sheetBaseline == nil else { return }
        sheetDraftID = UUID()
        sheetBaseline = project; sheetPlayhead = playhead; sheetBefore = before
    }

    func finishSheetDraft(apply: Bool) {
        guard let baseline = sheetBaseline else { return }
        sheetBaseline = nil
        sheetDraftID = nil
        before = sheetBefore
        if apply {
            if baseline != project {
                undoStack.append(baseline); redoStack.removeAll(); lastEditKey = nil
                project.lastEditedAt = .now; persist()
                if thumbnailsChanged(from: baseline, to: project) { scheduleThumbnails() }
            }
        } else {
            let previous = project
            project = baseline; playhead = sheetPlayhead
            if thumbnailsChanged(from: previous, to: baseline) { scheduleThumbnails() }
        }
        schedulePlayerRebuild()
    }

    func applyFilterToAll(_ filter: String, intensity: Double) {
        change { project in
            guard let indices = project.mainTrack?.indices else { return }
            for index in indices {
                project.mainTrack?[index].filterOverride = filter
                project.mainTrack?[index].intensityOverride = intensity
            }
        }
    }

    func beginInteractiveEdit() {
        if interactiveBaseline == nil { interactiveBaseline = project }
    }
    func updateInteractiveEdit(_ edit: (inout VideoProject) -> Void) {
        if interactiveBaseline == nil { interactiveBaseline = project }
        edit(&project)
    }
    func endInteractiveEdit() {
        guard let baseline = interactiveBaseline else { return }
        interactiveBaseline = nil
        guard baseline != project else { return }
        undoStack.append(baseline)
        redoStack.removeAll()
        lastEditKey = nil
        project.lastEditedAt = .now
        persist()
        schedulePlayerRebuild()
        if thumbnailsChanged(from: baseline, to: project) { scheduleThumbnails() }
    }

    private func thumbnailsChanged(from old: VideoProject, to new: VideoProject) -> Bool {
        guard let oldItems = old.mainTrack, let newItems = new.mainTrack else {
            return (old.mainTrack == nil) != (new.mainTrack == nil) || old.trimStart != new.trimStart || old.trimEnd != new.trimEnd
        }
        guard oldItems.count == newItems.count else { return true }
        return zip(oldItems, newItems).contains { a, b in
            a.id != b.id || a.kind != b.kind || a.filename != b.filename || a.sourceIn != b.sourceIn || a.sourceOut != b.sourceOut
        }
    }

    private func changedKey(from old: VideoProject, to new: VideoProject) -> String {
        if old.mainTrack != new.mainTrack {
            let before = old.mainTrack?.map(\.id) ?? []
            let after = new.mainTrack?.map(\.id) ?? []
            if before.count != after.count { return "mainTrack.append" }
            if before != after { return "mainTrack.reorder" }
            if let a = old.mainTrack, let b = new.mainTrack {
                if let pair = zip(a, b).first(where: { $0.filterOverride != $1.filterOverride || $0.intensityOverride != $1.intensityOverride || $0.adjustmentsOverride != $1.adjustmentsOverride }) {
                    return "mainTrack.grade.\(pair.0.id)"
                }
                if zip(a, b).contains(where: { $0.speed != $1.speed }) { return "mainTrack.speed" }
                if zip(a, b).contains(where: { $0.rotationDegrees != $1.rotationDegrees }) { return "mainTrack.rotate" }
                if zip(a, b).contains(where: { $0.kind == .image && $0.sourceOut != $1.sourceOut }) { return "mainTrack.imageDuration" }
            }
            return "mainTrack.trim"
        }
        if old.trimStart != new.trimStart { return "trimStart" }
        if old.trimEnd != new.trimEnd { return "trimEnd" }
        if old.speed != new.speed { return "speed" }
        if old.rotationQuarterTurns != new.rotationQuarterTurns || old.rotationDegrees != new.rotationDegrees { return "rotation" }
        if old.sourceVolume != new.sourceVolume { return "sourceVolume" }
        if old.filter != new.filter { return "filter" }
        if old.intensity != new.intensity { return "intensity" }
        if old.adjustments.brightness != new.adjustments.brightness { return "brightness" }
        if old.adjustments.contrast != new.adjustments.contrast { return "contrast" }
        if old.adjustments.saturation != new.adjustments.saturation { return "saturation" }
        if old.adjustments.shadows != new.adjustments.shadows { return "shadows" }
        if old.adjustments.vibrance != new.adjustments.vibrance { return "vibrance" }
        if old.adjustments.grain != new.adjustments.grain { return "grain" }
        if old.adjustments.softness != new.adjustments.softness { return "softness" }
        return "other"
    }

    func undo() {
        lastEditKey = nil
        guard let previous = undoStack.popLast() else { return }
        let current = project
        redoStack.append(current); project = previous; project.lastEditedAt = .now; persist(); rebuildPlayer()
        if thumbnailsChanged(from: current, to: project) { scheduleThumbnails() }
    }
    func redo() {
        lastEditKey = nil
        guard let next = redoStack.popLast() else { return }
        let current = project
        undoStack.append(current); project = next; project.lastEditedAt = .now; persist(); rebuildPlayer()
        if thumbnailsChanged(from: current, to: project) { scheduleThumbnails() }
    }
    private func persist() {
        do { try ProjectStore.save(project) } catch { errorMessage = error.localizedDescription }
    }

    private func schedulePlayerRebuild() {
        // Invalidate an in-flight build as soon as a newer edit arrives, rather than
        // allowing it to install during the debounce interval for the newer draft.
        playerBuildTask?.cancel()
        rebuildTask?.cancel()
        rebuildTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            rebuildPlayer()
        }
    }

    private func scheduleThumbnails() {
        thumbnailDebounceTask?.cancel()
        thumbnailDebounceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            makeThumbnail()
        }
    }

    func rebuildPlayer() {
#if DEBUG
        debugRebuilds += 1
        os_signpost(.event, log: vizPerformanceLog, name: "Player rebuild requested")
#endif
        guard FileManager.default.fileExists(atPath: ProjectStore.mediaURL(for: project).path) else { return }
        if project.mainTrack != nil { rebuildMainTrackPlayer(); return }
        playhead = min(max(playhead, project.trimStart), project.trimEnd)
        player.pause(); isPlaying = false
        playerBuildTask?.cancel()
        let snapshot = project
        let showBefore = before
        playerBuildTask = Task {
            do {
                if snapshot.audioLayers.isEmpty && snapshot.speed == 1 && snapshot.sourceVolume == 0.8 && !snapshot.sourceMuted && snapshot.sourceFadeIn == 0 && snapshot.sourceFadeOut == 0 {
                    try await installPlayerItem(asset: asset, mix: nil, snapshot: snapshot, before: showBefore)
                } else {
                    let (timeline, mix) = try await AudioEngine.build(project: snapshot)
                    guard !Task.isCancelled else { return }
                    try await installPlayerItem(asset: timeline, mix: mix, snapshot: snapshot, before: showBefore)
                }
            } catch { if !Task.isCancelled { errorMessage = error.localizedDescription } }
        }
        if observer == nil {
            observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.05, preferredTimescale: 600), queue: .main) { [weak self] time in
                guard let self else { return }
                Task { @MainActor in
                    guard !self.timelineScrubbing, !self.seekInFlight, self.pendingSeek == nil else { return }
                    let seconds = time.seconds
                    if seconds.isFinite { self.playhead = seconds * self.project.speed }
                    if seconds >= self.project.trimEnd / self.project.speed, self.isPlaying {
                        self.player.pause(); self.isPlaying = false
                        self.seek(to: self.project.trimStart)
                    }
                }
            }
        }
    }
    private func rebuildMainTrackPlayer() {
        playhead = min(max(0, playhead), project.playbackDuration)
        // Keep the current item visible and playing while the replacement composition
        // is prepared. It is replaced only after a successful, non-obsolete build.
        if player.currentItem == nil { previewReady = false }
        playerBuildTask?.cancel()
        let snapshot = project
        let showBefore = before
        playerBuildTask = Task {
#if DEBUG
            let signpost = OSSignpostID(log: vizPerformanceLog)
            os_signpost(.begin, log: vizPerformanceLog, name: "Main track build", signpostID: signpost)
            defer { os_signpost(.end, log: vizPerformanceLog, name: "Main track build", signpostID: signpost) }
#endif
            do {
                let built = try await MainTrackEngine.build(project: snapshot, before: showBefore, outputShortSide: 720)
                guard !Task.isCancelled else { return }
                let item = AVPlayerItem(asset: built.composition)
                item.videoComposition = built.videoComposition
                item.audioMix = built.audioMix
                let resumePlayback = isPlaying
                player.pause()
#if DEBUG
                debugItemWillReplace()
#endif
                player.replaceCurrentItem(with: item)
                sourceAspectRatio = built.canvasSize.width / max(1, built.canvasSize.height)
                seek(to: playhead)
                if resumePlayback { player.play() }
                for _ in 0..<100 {
                    guard !Task.isCancelled else { return }
                    if item.status == .readyToPlay { previewReady = true; break }
                    try? await Task.sleep(for: .milliseconds(100))
                }
            } catch { if !Task.isCancelled { errorMessage = error.localizedDescription } }
        }
        if observer == nil {
            observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.05, preferredTimescale: 600), queue: .main) { [weak self] time in
                guard let self else { return }
                Task { @MainActor in
                    guard !self.timelineScrubbing, !self.seekInFlight, self.pendingSeek == nil else { return }
                    let seconds = time.seconds
                    if seconds.isFinite { self.playhead = seconds }
                    if seconds >= self.project.playbackDuration - 0.02, self.isPlaying {
                        self.player.pause(); self.isPlaying = false; self.seek(to: 0)
                    }
                }
            }
        }
    }
    private func installPlayerItem(asset source: AVAsset, mix: AVAudioMix?,
                                   snapshot: VideoProject, before: Bool) async throws {
        let composition = try await FilterEngine.composition(for: snapshot, asset: source, before: before)
        guard !Task.isCancelled else { return }
        let item = AVPlayerItem(asset: source)
        item.videoComposition = composition
        item.audioMix = mix
#if DEBUG
        debugItemWillReplace()
#endif
        player.replaceCurrentItem(with: item)
        seek(to: playhead)
    }

    func reserveSheetAudioImport() -> UUID? {
        guard let sheetDraftID else { return nil }
        pendingSheetAudio += 1
        return sheetDraftID
    }

    func addAudio(url: URL, name: String, kind: AudioLayer.Kind, loop: Bool = false, sheetTicket: UUID? = nil) async {
        var copiedURL: URL?
        let draftID = sheetTicket ?? sheetDraftID
        if draftID != nil && sheetTicket == nil { pendingSheetAudio += 1 }
        defer { if draftID != nil { pendingSheetAudio -= 1 } }
        if let draftID, draftID != sheetDraftID { return }
        do {
            let filename = "audio-\(UUID().uuidString).\(url.pathExtension.lowercased())"
            let target = ProjectStore.audioURL(for: project, filename: filename)
            try await Task.detached(priority: .userInitiated) {
                try FileManager.default.copyItem(at: url, to: target)
            }.value
            copiedURL = target
            let duration = try await AVURLAsset(url: target).load(.duration).seconds
            guard duration.isFinite && duration > 0 else { throw AudioEngineError.missingAudio(name) }
            if let draftID, draftID != sheetDraftID {
                try? FileManager.default.removeItem(at: target)
                return
            }
            let endTime = project.mainTrack == nil ? project.trimEnd : project.playbackDuration
            let start = min(playhead, endTime - 0.05)
            let layer = AudioLayer(kind: kind, name: name, filename: filename, start: start,
                                   sourceDuration: duration, duration: min(duration, endTime - start), loop: loop)
            change { $0.audioLayers.append(layer) }
        } catch {
            if let copiedURL { try? FileManager.default.removeItem(at: copiedURL) }
            errorMessage = error.localizedDescription
        }
    }

    func addSticker(url: URL, name: String) {
        do {
            let data = try Data(contentsOf: url)
            guard data.count < 3_000_000 else { throw StickerError.unsupported }
            if ["png", "jpg", "jpeg"].contains(url.pathExtension.lowercased()) {
                guard UIImage(data: data)?.cgImage != nil else { throw StickerError.unsupported }
            } else {
                let test = DotLottieAnimation(lottieData: data, config: AnimationConfig(autoplay: false, width: 128, height: 128))
                guard test.totalFrames() > 0, test.frameImage() != nil else { throw StickerError.unsupported }
            }
            let filename = "sticker-\(UUID().uuidString).\(url.pathExtension.lowercased())"
            let target = ProjectStore.audioURL(for: project, filename: filename)
            try FileManager.default.copyItem(at: url, to: target)
            let endTime = project.mainTrack == nil ? project.trimEnd : project.playbackDuration
            let start = min(playhead, endTime - 0.1)
            let end = min(endTime, start + 3)
            change { $0.stickerLayers.append(StickerLayer(name: name, filename: filename,
                                                           start: start, end: end)) }
        } catch { errorMessage = error.localizedDescription }
    }
    func addOwnedGIF(data: Data, name: String) async {
        do {
            let gif = try await Task.detached(priority: .userInitiated) { try AnimatedGIF(data: data) }.value
            let filename = "sticker-\(UUID().uuidString).gif"
            let target = ProjectStore.audioURL(for: project, filename: filename)
            try await Task.detached(priority: .userInitiated) { try data.write(to: target, options: .atomic) }.value
            let endTime = project.mainTrack == nil ? project.trimEnd : project.playbackDuration
            let start = min(playhead, endTime - 0.1)
            let end = min(endTime, start + max(3, gif.duration))
            change { $0.stickerLayers.append(StickerLayer(name: name, filename: filename,
                                                           start: start, end: end)) }
        } catch { errorMessage = error.localizedDescription }
    }
    func addImageOverlay(data: Data, fileExtension: String = "png") async {
        guard data.count < 30_000_000,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else {
            errorMessage = "This image cannot be added to the video."; return
        }
        let filename = "overlay-\(UUID().uuidString).\(fileExtension.lowercased())"
        let target = ProjectStore.audioURL(for: project, filename: filename)
        do {
            try await Task.detached(priority: .userInitiated) { try data.write(to: target, options: .atomic) }.value
            let endTime = project.mainTrack == nil ? project.trimEnd : project.playbackDuration
            let start = min(playhead, endTime - 0.1)
            change { $0.imageOverlays.append(ImageOverlayLayer(filename: filename, start: start,
                                                                end: min(endTime, start + 3))) }
        } catch { errorMessage = error.localizedDescription }
    }
    @discardableResult func addText() -> UUID {
        let endTime = project.mainTrack == nil ? project.trimEnd : project.playbackDuration
        let start = min(playhead, endTime - 0.1)
        let layer = TextLayer(start: start, end: min(endTime, start + 3))
        change { $0.textLayers.append(layer) }
        return layer.id
    }
    // Scroll geometry can report the same player tick repeatedly. Suppress only
    // identical requests in this direct-scroll session, never nearby frames.
    @ObservationIgnored private var lastTimelineSeek: CMTime?
    func resetTimelineSeekDeduplication() { lastTimelineSeek = nil }
    func seekFromTimeline(to seconds: Double) {
        let clamped = project.mainTrack != nil
            ? min(max(seconds, 0), project.playbackDuration)
            : min(max(seconds, project.trimStart), project.trimEnd)
        let playerTime = project.mainTrack != nil ? clamped : clamped / max(0.1, project.speed)
        let tick = CMTime(seconds: playerTime, preferredTimescale: 600)
        guard lastTimelineSeek.map({ CMTimeCompare($0, tick) != 0 }) ?? true else { return }
        lastTimelineSeek = tick
        seek(to: seconds)
    }
    func seek(to seconds: Double) {
#if DEBUG
        debugSeekRequests += 1
        VizTrimDiagnostics.record("seek_request seconds=\(seconds) generation=\(debugItemGeneration)")
        os_signpost(.event, log: vizPerformanceLog, name: "Seek requested")
#endif
        if project.mainTrack != nil {
            let clamped = min(max(seconds, 0), project.playbackDuration)
            playhead = clamped
            enqueueSeek(CMTime(seconds: clamped, preferredTimescale: 600))
            return
        }
        let clamped = min(max(seconds, project.trimStart), project.trimEnd)
        playhead = clamped
        enqueueSeek(CMTime(seconds: clamped / max(0.1, project.speed), preferredTimescale: 600))
    }

    private func enqueueSeek(_ time: CMTime) {
#if DEBUG
        if debugLastSeekTick.map({ CMTimeCompare($0, time) != 0 }) ?? true { debugDistinctSeekTicks += 1 }
        debugLastSeekTick = time
        let bin = Int64((time.seconds * 30).rounded())
        if debugLastThirtyHzBin != bin { debugDistinctThirtyHzBins += 1 }
        debugLastThirtyHzBin = bin
        if pendingSeek != nil { debugOverwrittenPendingSeeks += 1 }
#endif
        pendingSeek = time
        guard !seekInFlight else { return }
        performPendingSeek()
    }

    private func performPendingSeek() {
        guard let time = pendingSeek else { return }
#if DEBUG
        debugSeekSubmissions += 1
#endif
        pendingSeek = nil
        seekInFlight = true
#if DEBUG
        let log = vizPerformanceLog
        let signpost = OSSignpostID(log: log)
        let seekGeneration = debugItemGeneration
        VizTrimDiagnostics.record("seek_submit seconds=\(time.seconds) generation=\(seekGeneration)")
        os_signpost(.begin, log: log, name: "Player seek completion", signpostID: signpost, "generation=%{public}llu", seekGeneration)
#endif
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
#if DEBUG
            // AVPlayer's seek completion is not evidence of a displayed frame.
            os_signpost(.end, log: log, name: "Player seek completion", signpostID: signpost)
#endif
            Task { @MainActor [weak self] in
#if DEBUG
                // Diagnostic only: make completion processing overlap a later item replacement.
                if ProcessInfo.processInfo.arguments.contains("-VizDelaySeekCompletion") {
                    try? await Task.sleep(for: .milliseconds(500))
                }
#endif
                guard let self else { return }
#if DEBUG
                self.debugSeekCompletions += 1
                VizTrimDiagnostics.record("seek_completion generation=\(seekGeneration) current=\(self.debugItemGeneration)")
                VizTrimDiagnostics.flush()
                if seekGeneration != self.debugItemGeneration {
                    self.debugStaleSeekCompletions += 1
                    os_signpost(.event, log: vizPerformanceLog, name: "Seek completed after item replacement", "seek=%{public}llu current=%{public}llu", seekGeneration, self.debugItemGeneration)
                }
#endif
                self.seekInFlight = false
                self.performPendingSeek()
            }
        }
    }
    func togglePlay() {
        if project.mainTrack != nil {
            if isPlaying { player.pause(); isPlaying = false }
            else { if playhead >= project.playbackDuration - 0.05 { seek(to: 0) }; player.play(); isPlaying = true }
            return
        }
        if isPlaying { player.pause(); isPlaying = false }
        else { if playhead >= project.trimEnd - 0.05 { seek(to: project.trimStart) }; player.play(); isPlaying = true }
    }
    func toggleBefore() { before.toggle(); rebuildPlayer() }

    private func makeThumbnail() {
        if project.mainTrack != nil { makeMainTrackThumbnails(); return }
        thumbnailTask?.cancel()
        thumbnailWorker?.cancel()
        let url = ProjectStore.mediaURL(for: project)
        let start = project.trimStart
        let duration = project.duration
        let worker = Task.detached(priority: .utility) { () async -> [Data] in
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 180, height: 180)
                var frames: [Data] = []
                for index in 0..<8 {
                    guard !Task.isCancelled else { break }
                    let time = CMTime(seconds: start + duration * Double(index) / 8, preferredTimescale: 600)
                    guard let image = try? await VideoFrameGenerator.image(generator, at: time) else { continue }
                    let bytes = NSMutableData()
                    guard let destination = CGImageDestinationCreateWithData(bytes, "public.jpeg" as CFString, 1, nil) else { continue }
                    CGImageDestinationAddImage(destination, image, nil)
                    if CGImageDestinationFinalize(destination) { frames.append(bytes as Data) }
                }
                return frames
            }
        thumbnailWorker = worker
        thumbnailTask = Task { @MainActor in
            let data = await worker.value
            guard !Task.isCancelled else { return }
            timelineFrames = data.compactMap(UIImage.init(data:))
            thumbnail = timelineFrames.first
            thumbnailData = data.first
            if timelineFrames.isEmpty { errorMessage = "This simulator could not decode video frames from this clip. Playback and export may also fail." }
        }
    }

    private func makeMainTrackThumbnails() {
        thumbnailTask?.cancel(); thumbnailWorker?.cancel()
        let snapshot = project
        thumbnailTask = Task {
#if DEBUG
            let thumbnailStart = Date()
            debugThumbnailPasses += 1
            let signpost = OSSignpostID(log: vizPerformanceLog)
            os_signpost(.begin, log: vizPerformanceLog, name: "Main track thumbnails", signpostID: signpost)
            defer { os_signpost(.end, log: vizPerformanceLog, name: "Main track thumbnails", signpostID: signpost) }
#endif
            var images: [UUID: UIImage] = [:]
            var strips: [UUID: [UIImage]] = [:]
            for item in snapshot.timelineItems {
                guard !Task.isCancelled else { return }
                let url = ProjectStore.mediaURL(for: snapshot, item: item)
                if item.kind == .image {
                    let worker = Task.detached(priority: .utility) { () -> Data? in
                        guard !Task.isCancelled,
                              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                              let frame = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                                kCGImageSourceCreateThumbnailFromImageAlways: true,
                                kCGImageSourceCreateThumbnailWithTransform: true,
                                kCGImageSourceThumbnailMaxPixelSize: 240
                              ] as CFDictionary) else { return nil }
                        let bytes = NSMutableData()
                        guard let destination = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil) else { return nil }
                        CGImageDestinationAddImage(destination, frame, nil)
                        guard !Task.isCancelled, CGImageDestinationFinalize(destination) else { return nil }
                        return bytes as Data
                    }
                    let data = await withTaskCancellationHandler {
                        await worker.value
                    } onCancel: {
                        worker.cancel()
                    }
                    guard !Task.isCancelled else { return }
                    if let data, let image = UIImage(data: data) { images[item.id] = image }
                    if let image = images[item.id] { strips[item.id] = [image] }
                    continue
                }
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 140, height: 140)
                for index in 0..<4 {
                    let sourceTime = item.sourceIn + (item.sourceOut - item.sourceIn) * (Double(index) + 0.5) / 4
                    if let frame = try? await VideoFrameGenerator.image(generator, at: CMTime(seconds: sourceTime, preferredTimescale: 600)) {
                        strips[item.id, default: []].append(UIImage(cgImage: frame))
                    }
                }
                images[item.id] = strips[item.id]?.first
            }
            guard !Task.isCancelled else { return }
#if DEBUG
            debugThumbnailFrames = strips.values.reduce(0) { $0 + $1.count }
            debugThumbnailMilliseconds = Date().timeIntervalSince(thumbnailStart) * 1000
#endif
            clipFrames = images
            clipStripFrames = strips
            thumbnail = snapshot.timelineItems.first.flatMap { images[$0.id] }
            thumbnailData = thumbnail?.jpegData(compressionQuality: 0.7)
        }
    }

    /// Copies imported media into the project before changing the timeline. A legacy project
    /// is converted only when the first append succeeds, with its existing layer times mapped
    /// from source time to project time.
    func appendMedia(_ sources: [URL]) async {
        guard !sources.isEmpty else { return }
        var additions: [MainTrackItem] = []
        var copied: [URL] = []
        do {
            for url in sources {
                let extensionName = url.pathExtension.lowercased()
                let kind: MainTrackItem.Kind = ["jpg", "jpeg", "png", "heic", "heif", "webp"].contains(extensionName) ? .image : .video
                let name = "clip-\(UUID().uuidString).\(extensionName.isEmpty ? (kind == .image ? "jpg" : "mov") : extensionName)"
                let target = ProjectStore.audioURL(for: project, filename: name)
                try await Task.detached(priority: .userInitiated) { try FileManager.default.copyItem(at: url, to: target) }.value
                copied.append(target)
                let duration: Double
                if kind == .image {
                    guard let source = CGImageSourceCreateWithURL(target as CFURL, nil), CGImageSourceGetCount(source) > 0 else { throw MainTrackError.invalidMedia(name) }
                    duration = 3
                } else {
                    let asset = AVURLAsset(url: target)
                    duration = try await asset.load(.duration).seconds
                    guard duration.isFinite && duration > 0, try await asset.loadTracks(withMediaType: .video).first != nil else { throw MainTrackError.invalidMedia(name) }
                    let generator = AVAssetImageGenerator(asset: asset)
                    generator.maximumSize = CGSize(width: 120, height: 120)
                    guard (try? await VideoFrameGenerator.image(generator, at: CMTime(seconds: min(0.2, duration / 2), preferredTimescale: 600))) != nil else { throw MainTrackError.invalidMedia(name) }
                }
                additions.append(MainTrackItem(kind: kind, filename: name, sourceOut: duration,
                                               sourceDuration: kind == .video ? duration : nil))
            }
            change { project in
                if project.mainTrack == nil {
                    let offset = project.trimStart
                    let speed = max(0.1, project.speed)
                    for index in project.textLayers.indices {
                        project.textLayers[index].start = max(0, (project.textLayers[index].start - offset) / speed)
                        project.textLayers[index].end = max(0, (project.textLayers[index].end - offset) / speed)
                    }
                    for index in project.stickerLayers.indices {
                        project.stickerLayers[index].start = max(0, (project.stickerLayers[index].start - offset) / speed)
                        project.stickerLayers[index].end = max(0, (project.stickerLayers[index].end - offset) / speed)
                    }
                    for index in project.imageOverlays.indices {
                        project.imageOverlays[index].start = max(0, (project.imageOverlays[index].start - offset) / speed)
                        project.imageOverlays[index].end = max(0, (project.imageOverlays[index].end - offset) / speed)
                    }
                    for index in project.audioLayers.indices {
                        project.audioLayers[index].start = max(0, (project.audioLayers[index].start - offset) / speed)
                        project.audioLayers[index].duration /= speed
                        project.audioLayers[index].fadeIn /= speed
                        project.audioLayers[index].fadeOut /= speed
                    }
                    project.mainTrack = project.timelineItems
                }
                project.mainTrack?.append(contentsOf: additions)
            }
        } catch {
            for url in copied { try? FileManager.default.removeItem(at: url) }
            errorMessage = "Could not add media: \(error.localizedDescription)"
        }
    }

    func moveMainItem(from source: Int, to destination: Int) {
        guard var items = project.mainTrack, items.indices.contains(source), items.indices.contains(destination), source != destination else { return }
        let item = items.remove(at: source)
        items.insert(item, at: destination)
        change { $0.mainTrack = items }
    }

    func deleteMainItem(id: UUID) {
        guard let items = project.mainTrack, items.count > 1,
              let index = items.firstIndex(where: { $0.id == id }) else { return }
        let boundary = items.prefix(index + 1).reduce(0) { $0 + $1.timelineDuration }
        let duration = items[index].timelineDuration
        change { project in
            project.mainTrack?.remove(at: index)
            project.remapLayerTimes(after: boundary, by: -duration)
        }
        seek(to: min(playhead, project.playbackDuration))
    }

    func changeImageDuration(id: UUID, seconds: Double) {
        guard let items = project.mainTrack, let index = items.firstIndex(where: { $0.id == id && $0.kind == .image }) else { return }
        let boundary = items.prefix(index + 1).reduce(0) { $0 + $1.timelineDuration }
        let newDuration = min(30, max(0.5, seconds))
        let delta = newDuration - items[index].timelineDuration
        change { project in
            project.mainTrack?[index].sourceOut = newDuration
            project.remapLayerTimes(after: boundary, by: delta)
        }
    }

    func setMainSpeed(id: UUID, speed: Double) {
        guard let items = project.mainTrack,
              let index = items.firstIndex(where: { $0.id == id && $0.kind == .video }) else { return }
        let speed = min(10, max(0.1, speed))
        let start = items.prefix(index).reduce(0) { $0 + $1.timelineDuration }
        let oldDuration = items[index].timelineDuration
        let newDuration = max(0.1, items[index].sourceOut - items[index].sourceIn) / max(0.1, speed)
        func mapped(_ time: Double) -> Double {
            if time <= start { return time }
            if time < start + oldDuration { return start + (time - start) * newDuration / oldDuration }
            return time + newDuration - oldDuration
        }
        let mappedPlayhead = mapped(playhead)
        change { project in
            project.mainTrack?[index].speed = speed
            for i in project.textLayers.indices {
                project.textLayers[i].start = mapped(project.textLayers[i].start)
                project.textLayers[i].end = mapped(project.textLayers[i].end)
            }
            for i in project.stickerLayers.indices {
                project.stickerLayers[i].start = mapped(project.stickerLayers[i].start)
                project.stickerLayers[i].end = mapped(project.stickerLayers[i].end)
            }
            for i in project.imageOverlays.indices {
                project.imageOverlays[i].start = mapped(project.imageOverlays[i].start)
                project.imageOverlays[i].end = mapped(project.imageOverlays[i].end)
            }
            for i in project.audioLayers.indices {
                let oldStart = project.audioLayers[i].start
                let oldEnd = oldStart + project.audioLayers[i].duration
                project.audioLayers[i].start = mapped(oldStart)
                project.audioLayers[i].duration = max(0.05, mapped(oldEnd) - mapped(oldStart))
            }
        }
        playhead = mappedPlayhead
    }

    func setMainRotation(id: UUID, degrees: Double) {
        change { project in
            guard let index = project.mainTrack?.firstIndex(where: { $0.id == id }) else { return }
            project.mainTrack?[index].rotationDegrees = degrees
        }
    }

    func mainItem(at time: Double) -> MainTrackItem? {
        var start = 0.0
        for item in project.timelineItems {
            if time < start + item.timelineDuration { return item }
            start += item.timelineDuration
        }
        return project.timelineItems.last
    }

    func trimMainVideo(id: UUID, isStart: Bool, sourceTime: Double) {
        if project.mainTrack == nil, id == project.id {
            change { project in
                if isStart { project.trimStart = min(max(0, sourceTime), project.trimEnd - 0.1) }
                else { project.trimEnd = max(min(project.sourceDuration, sourceTime), project.trimStart + 0.1) }
            }
            seek(to: isStart ? project.trimStart : project.trimEnd - 0.05)
            return
        }
        guard let items = project.mainTrack,
              let index = items.firstIndex(where: { $0.id == id && $0.kind == .video }) else { return }
        let earlier = items[index]
        let oldStart = items.prefix(index).reduce(0) { $0 + $1.timelineDuration }
        let oldEnd = oldStart + earlier.timelineDuration
        let newIn = isStart ? min(max(0, sourceTime), earlier.sourceOut - 0.1) : earlier.sourceIn
        let newOut = isStart ? earlier.sourceOut : max(min(earlier.sourceDuration ?? earlier.sourceOut, sourceTime), earlier.sourceIn + 0.1)
        let newDuration = (newOut - newIn) / max(0.1, earlier.speed)
        let newEnd = oldStart + newDuration
        change { project in
            project.mainTrack?[index].sourceIn = newIn
            project.mainTrack?[index].sourceOut = newOut
            project.remapLayerTimes(after: oldEnd, by: newEnd - oldEnd)
        }
        seek(to: oldStart + (isStart ? 0 : max(0, newDuration - 0.05)))
    }

    @discardableResult func splitMainVideo(id: UUID, at projectTime: Double) -> Bool {
        if project.mainTrack == nil {
            guard id == project.id else { return false }
            let local = (projectTime - project.trimStart) / max(0.1, project.speed)
            guard local >= 0.12, project.playbackDuration - local >= 0.12 else { return false }
            promoteLegacyTrack()
            return splitMainVideo(id: id, at: local)
        }
        guard let items = project.mainTrack,
              let index = items.firstIndex(where: { $0.id == id && $0.kind == .video }) else { return false }
        let item = items[index]
        let start = items.prefix(index).reduce(0) { $0 + $1.timelineDuration }
        let local = projectTime - start
        guard local >= 0.12, item.timelineDuration - local >= 0.12 else { return false }
        let sourceTime = item.sourceIn + local * max(0.1, item.speed)
        let split = CMTime(seconds: sourceTime, preferredTimescale: 600).seconds
        guard split - item.sourceIn >= 0.1, item.sourceOut - split >= 0.1 else { return false }
        var left = item
        var right = item
        left.sourceOut = split
        right.id = UUID()
        right.sourceIn = split
        change { project in
            project.mainTrack?.replaceSubrange(index...index, with: [left, right])
            // Additional layers are anchored to project time. Splitting does not change
            // total duration, so their start/end values intentionally remain unchanged.
        }
        return true
    }

    private func promoteLegacyTrack() {
        guard project.mainTrack == nil else { return }
        let legacyPlayhead = playhead
        change { project in
            let offset = project.trimStart
            let speed = max(0.1, project.speed)
            for i in project.textLayers.indices {
                project.textLayers[i].start = max(0, (project.textLayers[i].start - offset) / speed)
                project.textLayers[i].end = max(0, (project.textLayers[i].end - offset) / speed)
            }
            for i in project.stickerLayers.indices {
                project.stickerLayers[i].start = max(0, (project.stickerLayers[i].start - offset) / speed)
                project.stickerLayers[i].end = max(0, (project.stickerLayers[i].end - offset) / speed)
            }
            for i in project.imageOverlays.indices {
                project.imageOverlays[i].start = max(0, (project.imageOverlays[i].start - offset) / speed)
                project.imageOverlays[i].end = max(0, (project.imageOverlays[i].end - offset) / speed)
            }
            for i in project.audioLayers.indices {
                project.audioLayers[i].start = max(0, (project.audioLayers[i].start - offset) / speed)
                project.audioLayers[i].duration /= speed
                project.audioLayers[i].fadeIn /= speed
                project.audioLayers[i].fadeOut /= speed
            }
            project.mainTrack = project.timelineItems
        }
        playhead = max(0, (legacyPlayhead - project.trimStart) / max(0.1, project.speed))
    }

    func export(size: Int, fps: Int? = nil) async {
        guard !isExporting else { return }
        guard size > 0 && size <= 2160, fps == nil || [24, 30, 60].contains(fps!) else {
            errorMessage = "This export setting is unavailable."; return
        }
        if size == 2160 && fps == 60 {
            errorMessage = "4K at 60 FPS is unavailable in this export pipeline. Choose 30 FPS or 2K."
            return
        }
        if project.mainTrack != nil { await exportMainTrack(size: size, fps: fps); return }
        do {
            guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                errorMessage = "The source video is missing."; return
            }
            let natural = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let displayed = natural.applying(transform)
            let shortSide = min(abs(displayed.width), abs(displayed.height))
            guard shortSide > 0 else { errorMessage = "The source dimensions are unavailable."; return }
        } catch { errorMessage = "Could not read the source video: \(error.localizedDescription)"; return }
        for layer in project.imageOverlays {
            let url = ProjectStore.audioURL(for: project, filename: layer.filename)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 else {
                errorMessage = "An overlay image is missing or unreadable. Reimport it before exporting."
                return
            }
        }
        for layer in project.stickerLayers {
            let url = ProjectStore.audioURL(for: project, filename: layer.filename)
            guard let data = try? Data(contentsOf: url), data.count < 20_000_000 else { errorMessage = StickerError.unsupported.localizedDescription; return }
            if ["png", "jpg", "jpeg"].contains(url.pathExtension.lowercased()) {
                guard UIImage(data: data)?.cgImage != nil else { errorMessage = StickerError.unsupported.localizedDescription; return }
            } else if url.pathExtension.lowercased() == "gif" {
                guard (try? AnimatedGIF(data: data)) != nil else { errorMessage = AnimatedGIFError.invalid.localizedDescription; return }
            } else {
                let test = DotLottieAnimation(lottieData: data, config: AnimationConfig(autoplay: false, width: 128, height: 128))
                guard test.totalFrames() > 0, test.frameImage() != nil else { errorMessage = StickerError.unsupported.localizedDescription; return }
            }
        }
        if let exportURL { try? FileManager.default.removeItem(at: exportURL) }
        isExporting = true; exportProgress = 0; exportURL = nil; didSaveToPhotos = false; exportWasCancelled = false
        defer { isExporting = false; exportSession = nil }
        let preset = size <= 720 ? AVAssetExportPreset1280x720 :
            size <= 1080 ? AVAssetExportPreset1920x1080 : AVAssetExportPreset3840x2160
        let exportAsset: AVAsset
        let audioMix: AVAudioMix?
        if project.audioLayers.isEmpty && project.speed == 1 && project.sourceVolume == 0.8 && !project.sourceMuted && project.sourceFadeIn == 0 && project.sourceFadeOut == 0 { exportAsset = asset; audioMix = nil }
        else {
            do {
                let (timeline, mix) = try await AudioEngine.build(project: project)
                exportAsset = timeline; audioMix = mix
            } catch { errorMessage = error.localizedDescription; return }
        }
        guard let session = AVAssetExportSession(asset: exportAsset, presetName: preset) else {
            errorMessage = "This video cannot be exported at the selected resolution."; return
        }
        exportSession = session
        session.outputFileType = .mp4
        let videoComposition: AVMutableVideoComposition
        do { videoComposition = try await FilterEngine.composition(for: project, asset: exportAsset, outputShortSide: size) }
        catch { errorMessage = "Could not prepare video effects: \(error.localizedDescription)"; return }
        if let fps {
            videoComposition.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
            videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
        }
        session.videoComposition = videoComposition
        session.audioMix = audioMix
        session.timeRange = CMTimeRange(start: CMTime(seconds: project.trimStart / project.speed, preferredTimescale: 600),
                                        duration: CMTime(seconds: project.playbackDuration, preferredTimescale: 600))
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent("Viz-\(UUID().uuidString).mp4")
        let progressTask = Task { @MainActor in
            while !Task.isCancelled {
                exportProgress = session.progress
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        do {
            try await session.export(to: destination, as: .mp4)
            let result = AVURLAsset(url: destination)
            guard let encoded = try await result.loadTracks(withMediaType: .video).first else {
                throw ExportValidationError.missingVideo
            }
            let encodedSize = try await encoded.load(.naturalSize)
            let encodedShort = min(abs(encodedSize.width), abs(encodedSize.height))
            guard abs(encodedShort - Double(size)) <= 2 else {
                throw ExportValidationError.wrongResolution(expected: size, actual: Int(encodedShort))
            }
            if let fps {
                let actual = Double(try await encoded.load(.nominalFrameRate))
                guard abs(actual - Double(fps)) <= 1 else {
                    throw ExportValidationError.wrongFrameRate(expected: fps, actual: actual)
                }
            }
            exportProgress = 1
            exportURL = destination
        } catch {
            try? FileManager.default.removeItem(at: destination)
            if !exportWasCancelled { errorMessage = "Export failed: \(error.localizedDescription)" }
        }
        progressTask.cancel()
    }
    private func exportMainTrack(size: Int, fps: Int?) async {
        if let exportURL { try? FileManager.default.removeItem(at: exportURL) }
        isExporting = true; exportProgress = 0; exportURL = nil; didSaveToPhotos = false; exportWasCancelled = false
        defer { isExporting = false; exportSession = nil }
        do {
            let built = try await MainTrackEngine.build(project: project, outputShortSide: size, fps: fps)
            let preset = size <= 720 ? AVAssetExportPreset1280x720 : size <= 1080 ? AVAssetExportPreset1920x1080 : AVAssetExportPreset3840x2160
            guard let session = AVAssetExportSession(asset: built.composition, presetName: preset) else { throw MainTrackError.cannotCreateTrack }
            exportSession = session
            session.outputFileType = .mp4
            session.videoComposition = built.videoComposition
            session.audioMix = built.audioMix
            session.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: project.playbackDuration, preferredTimescale: 600))
            let destination = FileManager.default.temporaryDirectory.appendingPathComponent("Viz-\(UUID().uuidString).mp4")
            let progressTask = Task { @MainActor in
                while !Task.isCancelled { exportProgress = session.progress; try? await Task.sleep(for: .milliseconds(100)) }
            }
            defer { progressTask.cancel() }
            do {
                try await session.export(to: destination, as: .mp4)
                let result = AVURLAsset(url: destination)
                guard let encoded = try await result.loadTracks(withMediaType: .video).first else { throw ExportValidationError.missingVideo }
                let encodedSize = try await encoded.load(.naturalSize)
                let encodedShort = min(abs(encodedSize.width), abs(encodedSize.height))
                guard abs(encodedShort - Double(size)) <= 2 else { throw ExportValidationError.wrongResolution(expected: size, actual: Int(encodedShort)) }
                if let fps {
                    let actual = Double(try await encoded.load(.nominalFrameRate))
                    guard abs(actual - Double(fps)) <= 1 else { throw ExportValidationError.wrongFrameRate(expected: fps, actual: actual) }
                }
                exportProgress = 1; exportURL = destination
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        } catch { if !exportWasCancelled { errorMessage = "Export failed: \(error.localizedDescription)" } }
    }
    func cancelExport() { exportWasCancelled = true; exportSession?.cancelExport() }
    func saveToPhotos() async {
        guard let exportURL else { return }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { errorMessage = "Allow Photos access to save the video."; return }
        do {
            try await Task.detached(priority: .userInitiated) {
                try PhotoSaveService.save(exportURL)
            }.value
            didSaveToPhotos = true
        } catch { errorMessage = "Could not save video: \(error.localizedDescription)" }
    }
    deinit {
        MainActor.assumeIsolated {
            if let observer { player.removeTimeObserver(observer) }
        }
    }
}

nonisolated enum ExportValidationError: LocalizedError {
    case missingVideo
    case wrongResolution(expected: Int, actual: Int)
    case wrongFrameRate(expected: Int, actual: Double)
    var errorDescription: String? {
        switch self {
        case .missingVideo: "The exported file has no video."
        case .wrongResolution(let expected, let actual): "The encoder produced \(actual)p instead of \(expected)p. Choose another setting."
        case .wrongFrameRate(let expected, let actual): "The encoder produced \(Int(actual.rounded())) FPS instead of \(expected) FPS. Choose another setting."
        }
    }
}

nonisolated enum PhotoSaveService {
    static func save(_ url: URL) throws {
        try PHPhotoLibrary.shared().performChangesAndWait {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }
}
