import Foundation
import Combine
import AVFoundation

@MainActor protocol ExportOperation: AnyObject {
    func run(to url: URL) async throws
    func cancel()
}
@MainActor final class OriginalCopyExportOperation: ExportOperation {
    private let source: URL
    init(source: URL) { self.source = source }
    func run(to url: URL) async throws {
        let source = source
        try await Task.detached { try FileManager.default.copyItem(at: source, to: url) }.value
        try Task.checkCancellation()
    }
    func cancel() { }
}
@MainActor final class AVExportOperation: ExportOperation {
    private let session: AVAssetExportSession
    private let fileType: AVFileType
    private let progressChanged: (@MainActor (Double) -> Void)?
    init(session: AVAssetExportSession, fileType: AVFileType = .mp4, progress: (@MainActor (Double) -> Void)? = nil) {
        self.session = session; self.fileType = fileType; progressChanged = progress
    }
    func run(to url: URL) async throws {
        let updates = Task {
            for await state in session.states(updateInterval: 0.15) {
                guard !Task.isCancelled else { break }
                if case .exporting(let progress) = state { progressChanged?(progress.fractionCompleted) }
            }
        }
        defer { updates.cancel() }
        try await session.export(to: url, as: fileType)
        progressChanged?(1)
    }
    func cancel() { /* The owning task cancels the modern async export. */ }
}
@MainActor final class ExportLifecycle: ObservableObject {
    enum State: Equatable { case idle, running, completed, cancelled, failed(String) }
    @Published private(set) var state: State = .idle
    private var task: Task<Void, Error>?
    private var operation: ExportOperation?
    private var cancelRequested = false

    func run(operation: ExportOperation, destination: URL) async -> Bool {
        guard state != .running else { return false }
        cancelRequested = false; self.operation = operation; state = .running
        let job = Task { try await operation.run(to: destination) }
        task = job
        defer { task = nil; self.operation = nil }
        do {
            try await job.value
            if cancelRequested || job.isCancelled {
                try? FileManager.default.removeItem(at: destination); state = .cancelled; return false
            }
            state = .completed; return true
        } catch {
            try? FileManager.default.removeItem(at: destination)
            if cancelRequested || job.isCancelled || error is CancellationError { state = .cancelled }
            else { state = .failed(error.localizedDescription) }
            return false
        }
    }
    func cancel() {
        guard state == .running else { return }
        cancelRequested = true
        task?.cancel()
        operation?.cancel()
    }
}

#if DEBUG
/// A test-only in-flight export: creates a partial output and waits for cancellation.
/// The production AVFoundation operation is never delayed or replaced in release builds.
@MainActor final class HeldTestExportOperation: ExportOperation {
    private let started: () -> Void
    private var continuation: CheckedContinuation<Void, Error>?
    init(started: @escaping () -> Void) { self.started = started }
    func run(to url: URL) async throws {
        try Data("partial test output".utf8).write(to: url)
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            started()
        }
    }
    func cancel() {
        let pending = continuation
        continuation = nil
        pending?.resume(throwing: CancellationError())
    }
}
#endif
