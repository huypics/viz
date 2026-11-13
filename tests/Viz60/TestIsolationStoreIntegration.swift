import Foundation
import AVFoundation
import CoreMedia

@main struct TestIsolationStoreIntegration {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("viz-isolation-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let metadata = root.appendingPathComponent("timeline.json")
        let original = Data("existing non-test project".utf8)
        try original.write(to: metadata)
        let input = root.appendingPathComponent("fixture.mov")
        try Data("fixture".utf8).write(to: input)
        let store = TimelineProjectStore(directory: root)
        for namespace in [UUID().uuidString, "invalid-namespace"] {
            setenv(Viz60Storage.testKey, namespace, 1)
            do { _ = try store.load(); fatalError("Unexpectedly opened a non-test project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            do { try store.save(TimelineProject()); fatalError("Unexpectedly wrote non-test project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            do { _ = try store.copyMedia(input); fatalError("Unexpectedly copied into non-test project") }
            catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
            guard try Data(contentsOf: metadata) == original else { fatalError("Non-test metadata changed") }
            guard try FileManager.default.contentsOfDirectory(atPath: root.path).count == 2 else { fatalError("Unexpected test-owned file") }
        }
        unsetenv(Viz60Storage.testKey)
        print("PASS valid and malformed test namespaces refuse reads and writes to a non-test directory; existing bytes unchanged")
    }
}
