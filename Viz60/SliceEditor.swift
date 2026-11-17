import Foundation
import AVFoundation
import CoreMedia
import Combine

@MainActor
final class SliceEditor: ObservableObject {
    let player = AVPlayer()
    @Published private(set) var duration = CMTime.zero
    @Published private(set) var aspectRatio: CGFloat = 9 / 16
    @Published var error: String?
    @Published private(set) var output: URL?
    @Published private(set) var exporting = false
    private var source: URL?
    var mediaIdentifier: String { source?.lastPathComponent ?? "" }
    private let scale: CMTimeScale = 60000
    private var timeObserver: Any?
    private var loadGeneration = 0
    private var restoreTask: Task<Void, Never>?
    private var exportCancelled = false
    let exportLifecycle = ExportLifecycle()
    private var effects: VideoEffects?
    private var effectGeneration = 0
    @Published var effectEnabled = false {
        didSet { output = nil; Task { await updatePreviewEffect() } }
    }
    private let effectSettings = VideoEffectSettings()
    private func effectsProcessor() throws -> VideoEffects {
        if let effects { return effects }
        let created = try VideoEffects(); effects = created; return created
    }
    private func updatePreviewEffect() async {
        effectGeneration += 1
        let generation = effectGeneration
        guard let item = player.currentItem else { return }
#if DEBUG
        let debugURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("effect-diagnostic.txt")
        let itemName = (item.asset as? AVURLAsset)?.url.lastPathComponent ?? "non-url"
        let previousTrace = String(((try? String(contentsOf: debugURL, encoding: .utf8)) ?? "").suffix(8192))
        try? (previousTrace + "\nenabled=\(effectEnabled) source=\(source?.lastPathComponent ?? "none") item=\(itemName) generation=\(generation)").write(to: debugURL, atomically: true, encoding: .utf8)
#endif
        if !effectEnabled { item.videoComposition = nil; _ = await player.seek(to: player.currentTime(), toleranceBefore: .zero, toleranceAfter: .zero); return }
        do {
            let composition = try await effectsProcessor().composition(asset: item.asset, settings: effectSettings)
            guard generation == effectGeneration, item === player.currentItem, effectEnabled else { return }
            item.videoComposition = composition
            _ = await player.seek(to: player.currentTime(), toleranceBefore: .zero, toleranceAfter: .zero)
        } catch {
#if DEBUG
            let existing = (try? String(contentsOf: debugURL, encoding: .utf8)) ?? ""
            try? (existing + " error=\(error.localizedDescription)").write(to: debugURL, atomically: true, encoding: .utf8)
#endif
            if generation == effectGeneration { effectEnabled = false; self.error = error.localizedDescription }
        }
    }
    @Published private(set) var importing = false
#if DEBUG
    @Published var importTrace = "idle"
    @Published private(set) var controlledExportStatus = "idle"
    private var usedControlledExport = false
#endif
    private var mediaDirectory: URL {
        Viz60Storage.directory("Viz60Media")
    }
    private var sessionStore: SliceSessionStore { SliceSessionStore(directory: mediaDirectory) }

    init() {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, self.player.rate != 0, self.duration.seconds > 0 else { return }
                if CMTimeCompare(time, self.end) >= 0 {
                    self.player.pause()
                    self.player.seek(to: self.start, toleranceBefore: .zero, toleranceAfter: .zero)
                }
            }
        }
        // Capture before scheduling: an import may begin before the task runs.
        let restoreGeneration = loadGeneration
        restoreTask = Task { [weak self] in
            guard let self else { return }
            await self.restore(generation: restoreGeneration)
        }
    }
    deinit { if let timeObserver { player.removeTimeObserver(timeObserver) } }
    @discardableResult private func persist(verify: Bool = false) -> Bool {
        guard let source, duration.seconds > 0 else { return false }
        var testProjectID: UUID? = nil
#if DEBUG
        if let namespace = ProcessInfo.processInfo.environment[Viz60Storage.testKey] { testProjectID = UUID(uuidString: namespace) }
#endif
        let value = SliceSession(filename: source.lastPathComponent, start: startSeconds, end: endSeconds, testProjectID: testProjectID)
        do {
            try sessionStore.save(value)
            if verify {
                guard try sessionStore.load() == value else {
                    throw CocoaError(.fileWriteUnknown)
                }
            }
            return true
        }
        catch { self.error = "Could not save your edit: \(error.localizedDescription)"; return false }
    }
    private func restore(generation: Int) async {
        guard generation == loadGeneration else { return }
        guard FileManager.default.fileExists(atPath: sessionStore.metadata.path) else { return }
        do {
            let session = try sessionStore.load()
            let url = mediaDirectory.appendingPathComponent(session.filename)
            let asset = AVURLAsset(url: url)
            try await install(asset: asset, url: url, start: session.start, end: session.end, generation: generation)
        } catch is CancellationError {
            return
        } catch { self.error = "Could not reopen your edit: \(error.localizedDescription)" }
    }
    private func install(asset: AVURLAsset, url: URL, start: Double, end: Double?, generation: Int) async throws {
        let length = try await asset.load(.duration)
        guard length.isNumeric, length.seconds.isFinite, length.seconds >= 0.1,
              let track = try await asset.loadTracks(withMediaType: .video).first else { throw ImportError.unsupported }
        try await MediaColorPolicy.validate(track)
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let oriented = CGRect(origin: .zero, size: size).applying(transform).standardized.size
        guard generation == loadGeneration, !Task.isCancelled else { throw CancellationError() }
        player.pause(); duration = .zero; source = url; output = nil
        startSeconds = max(0, min(start, length.seconds - 0.1))
        endSeconds = max(startSeconds + 0.1, min(end ?? length.seconds, length.seconds))
        duration = length
        aspectRatio = abs(oriented.width / max(oriented.height, 1))
        player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
        await updatePreviewEffect()
        _ = await player.seek(to: self.start, toleranceBefore: .zero, toleranceAfter: .zero)
    }
    @Published var startSeconds = 0.0 {
        didSet {
            guard duration.seconds > 0 else { return }
            if startSeconds > endSeconds - 0.1 { startSeconds = max(0, endSeconds - 0.1) }
            output = nil; persist()
            player.seek(to: start, toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }
    @Published var endSeconds = 0.0 {
        didSet {
            guard duration.seconds > 0 else { return }
            if endSeconds < startSeconds + 0.1 { endSeconds = min(duration.seconds, startSeconds + 0.1) }
            output = nil; persist()
            player.seek(to: CMTimeMaximum(start, CMTimeSubtract(end, CMTime(value: 1, timescale: 30))), toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }
    var start: CMTime { CMTime(seconds: startSeconds, preferredTimescale: scale) }
    var end: CMTime { CMTime(seconds: endSeconds, preferredTimescale: scale) }

    func importVideo(_ result: Result<URL, Error>) async {
#if DEBUG
        importTrace = "callback"
#endif
        guard !importing && !exporting else { return }
        importing = true
        defer { importing = false }
        var copy: URL?
        do {
            let url = try result.get()
            // A failed replacement must not cancel the only restoration of the
            // saved edit. Finish restoration before a new import owns the player.
            await restoreTask?.value
            try Task.checkCancellation()
            try sessionStore.verifyTestOwnership()
            loadGeneration += 1
            let generation = loadGeneration
#if DEBUG
            importTrace = "selected"
#endif
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let directory = mediaDirectory
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let destination = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension)
            copy = destination
            try await Task.detached { try FileManager.default.copyItem(at: url, to: destination) }.value
#if DEBUG
            importTrace = "copied"
#endif
            let previous = source
            try await install(asset: AVURLAsset(url: destination), url: destination, start: 0, end: nil, generation: generation)
            if persist(verify: true), let previous, previous != destination { try? FileManager.default.removeItem(at: previous) }
#if DEBUG
            importTrace = "completed"
#endif
        } catch {
#if DEBUG
            importTrace = "error: \(error.localizedDescription)"
#endif
            if let copy { try? FileManager.default.removeItem(at: copy) }
            if !(error is CancellationError) && (error as NSError).code != NSUserCancelledError { self.error = error.localizedDescription }
        }
    }

    func export() async {
        guard !exporting, !importing, let source, CMTimeCompare(end, start) > 0 else { return }
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            error = "This video cannot be exported on this device."; return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Viz60-\(UUID().uuidString).mp4")
        exporting = true
        exportCancelled = false
        defer { exporting = false }
        if effectEnabled {
            do { session.videoComposition = try await effectsProcessor().composition(asset: asset, settings: effectSettings) }
            catch { self.error = error.localizedDescription; return }
        }
        guard !exportCancelled else { return }
        session.timeRange = CMTimeRange(start: start, end: end)
#if DEBUG
        let report = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("export-diagnostic.txt")
        try? "source=\(source.lastPathComponent) outputFile=\(url.lastPathComponent) requested=\(start.seconds),\(end.seconds) session=\(session.timeRange.start.seconds),\(session.timeRange.duration.seconds) effect=\(effectEnabled)".write(to: report, atomically: true, encoding: .utf8)
#endif
        var operation: ExportOperation = AVExportOperation(session: session)
#if DEBUG
        let controlled = ProcessInfo.processInfo.arguments.contains("-Viz60ControlledCancel") && !usedControlledExport
        if controlled {
            usedControlledExport = true
            operation = HeldTestExportOperation { [weak self] in self?.controlledExportStatus = "held-with-partial" }
        }
#endif
        let success = await exportLifecycle.run(operation: operation, destination: url)
#if DEBUG
        if controlled {
            let removed = !FileManager.default.fileExists(atPath: url.path)
            controlledExportStatus = !success && exportLifecycle.state == .cancelled && removed ? "cancelled-clean" : "unexpected-result"
        }
        if success, let length = try? await AVURLAsset(url: url).load(.duration) {
            if let old = try? String(contentsOf: report, encoding: .utf8) { try? (old + " output=\(length.seconds)").write(to: report, atomically: true, encoding: .utf8) }
        }
#endif
        if success && !exportCancelled { output = url }
        else if success { try? FileManager.default.removeItem(at: url) }
        else if case .failed(let message) = exportLifecycle.state { error = message }
    }

    func cancelExport() {
        guard exporting else { return }
        exportCancelled = true
        exportLifecycle.cancel()
    }
    enum ImportError: LocalizedError {
        case unsupported
        var errorDescription: String? { "Choose a readable video at least 0.1 seconds long." }
    }
}
