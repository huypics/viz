import Foundation

@MainActor final class ControlledExport: ExportOperation {
    var started = false
    var cancelled = false
    var continuation: CheckedContinuation<Void, Error>?
    func run(to url: URL) async throws {
        try Data("partial".utf8).write(to: url)
        started = true
        try await withCheckedThrowingContinuation { continuation = $0 }
    }
    func cancel() { cancelled = true; let pending = continuation; continuation = nil; pending?.resume(throwing: CancellationError()) }
    func complete() { let pending = continuation; continuation = nil; pending?.resume() }
}
@main struct ExportLifecycleIntegration {
    @MainActor static func main() async throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let project = directory.appendingPathComponent("project.txt")
        try Data("unchanged".utf8).write(to: project)
        let output = directory.appendingPathComponent("output.mp4")
        let lifecycle = ExportLifecycle()
        let first = ControlledExport()
        let firstTask = Task { await lifecycle.run(operation: first, destination: output) }
        while !first.started { await Task.yield() }
        guard lifecycle.state == .running else { fatalError("not running") }
        lifecycle.cancel()
        let cancelled = await firstTask.value
        guard !cancelled, lifecycle.state == .cancelled, first.cancelled, !FileManager.default.fileExists(atPath: output.path) else { fatalError("cancel cleanup") }
        guard try String(contentsOf: project, encoding: .utf8) == "unchanged" else { fatalError("project changed") }
        let race = ControlledExport()
        let raceTask = Task { await lifecycle.run(operation: race, destination: output) }
        while !race.started { await Task.yield() }
        race.complete(); lifecycle.cancel()
        let raceResult = await raceTask.value
        guard !raceResult, lifecycle.state == .cancelled, !FileManager.default.fileExists(atPath: output.path) else { fatalError("completion/cancel race") }
        let complete = ControlledExport()
        let completedTask = Task { await lifecycle.run(operation: complete, destination: output) }
        while !complete.started { await Task.yield() }
        complete.complete()
        let success = await completedTask.value
        lifecycle.cancel()
        guard success, lifecycle.state == .completed, FileManager.default.fileExists(atPath: output.path) else { fatalError("late cancel") }
        print("PASS cancel cleanup, project preservation, completion/cancel race, late cancel")
    }
}
