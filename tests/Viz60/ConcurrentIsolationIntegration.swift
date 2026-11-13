import Foundation
import Darwin

/// Each child owns a namespace reserved by this test. Neither child is allowed
/// to write the other namespace, even when they run at the same time.
@main struct ConcurrentIsolationIntegration {
    static func main() throws {
        let arguments = CommandLine.arguments
        if arguments.count == 4, arguments[1] == "child" {
            guard let own = UUID(uuidString: arguments[2]), let other = UUID(uuidString: arguments[3]) else { fatalError("Invalid namespace") }
            setenv(Viz60Storage.testKey, own.uuidString, 1)
            let ownStore = TimelineProjectStore(directory: Viz60Storage.directory("Viz60Timeline"))
            let project = TimelineProject(id: own)
            try ownStore.save(project)
            guard try ownStore.load() == project else { fatalError("Own project changed") }
            let originalBytes = try Data(contentsOf: ownStore.metadata)
            do {
                try ownStore.save(TimelineProject(id: other))
                throw NSError(domain: "VizIsolationTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "Mismatched project ID was saved"])
            } catch {
                guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error }
            }
            guard try Data(contentsOf: ownStore.metadata) == originalBytes else { fatalError("Mismatched ID changed the project") }
            let ownDir = Viz60Storage.directory("Viz60Timeline")
            let otherDir = ownDir.deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent(other.uuidString, isDirectory: true).appendingPathComponent("Viz60Timeline", isDirectory: true)
            do { try TimelineProjectStore(directory: otherDir).save(TimelineProject()); fatalError("Wrote another test's project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            // Simulate an unexpected existing fixture inside this test-owned
            // directory. Reads, replacement and media copies must all fail.
            try JSONEncoder().encode(TimelineProject(id: other)).write(to: ownStore.metadata, options: .atomic)
            let unexpectedBytes = try Data(contentsOf: ownStore.metadata)
            do { _ = try ownStore.load(); fatalError("Loaded an unexpected project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            do { try ownStore.save(project); fatalError("Replaced an unexpected project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            do { _ = try ownStore.copyMedia(ownStore.directory.appendingPathComponent("missing.mov")); fatalError("Copied into an unexpected project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            guard try Data(contentsOf: ownStore.metadata) == unexpectedBytes else { fatalError("Unexpected project bytes changed") }
            try originalBytes.write(to: ownStore.metadata, options: .atomic)
            print("PASS child \(own.uuidString)")
            return
        }
        let ids = [UUID(), UUID()]
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Viz60UITestRuns", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var reserved: [URL] = []
        let ownership = UUID().uuidString
        defer {
            for directory in reserved {
                let marker = directory.appendingPathComponent("test-owner")
                guard (try? String(contentsOf: marker, encoding: .utf8)) == ownership,
                      let contents = try? FileManager.default.contentsOfDirectory(atPath: directory.path),
                      Set(contents).isSubset(of: ["test-owner", "Viz60Timeline"]) else { continue }
                let project = directory.appendingPathComponent("Viz60Timeline", isDirectory: true)
                if FileManager.default.fileExists(atPath: project.path) {
                    guard let files = try? FileManager.default.contentsOfDirectory(atPath: project.path),
                          Set(files).isSubset(of: ["timeline.json"]) else { continue }
                }
                try? FileManager.default.removeItem(at: directory)
            }
        }
        for id in ids {
            let directory = root.appendingPathComponent(id.uuidString, isDirectory: true)
            // Do not reuse or delete an existing namespace under any condition.
            guard directory.path.withCString({ mkdir($0, 0o700) }) == 0 else { fatalError("Namespace reservation failed or already exists") }
            reserved.append(directory)
            try ownership.write(to: directory.appendingPathComponent("test-owner"), atomically: true, encoding: .utf8)
        }
        let children = ids.indices.map { index -> Process in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: arguments[0])
            process.arguments = ["child", ids[index].uuidString, ids[1 - index].uuidString]
            return process
        }
        for child in children { try child.run() }
        for child in children { child.waitUntilExit() }
        guard children.allSatisfy({ $0.terminationStatus == 0 }) else {
            throw NSError(domain: "VizIsolationTest", code: 2, userInfo: [NSLocalizedDescriptionKey: "A test child failed"])
        }
        for (id, directory) in zip(ids, reserved) {
            let metadata = directory.appendingPathComponent("Viz60Timeline/timeline.json")
            let loaded = try JSONDecoder().decode(TimelineProject.self, from: Data(contentsOf: metadata))
            guard loaded.id == id else { fatalError("Wrong namespace contents") }
        }
        print("PASS concurrent UUID-scoped stores refuse cross-namespace writes")
    }
}
