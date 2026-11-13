import Foundation
import Darwin

@main struct TestSliceSessionIsolation {
    static func main() throws {
        let namespace = UUID()
        setenv(Viz60Storage.testKey, namespace.uuidString, 1)
        defer { unsetenv(Viz60Storage.testKey) }
        let directory = Viz60Storage.directory("Viz60Media")
        let owner = directory.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: owner.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard owner.path.withCString({ mkdir($0, 0o700) }) == 0 else { throw CocoaError(.fileWriteFileExists) }
        let token = UUID().uuidString
        try token.write(to: owner.appendingPathComponent("test-owner"), atomically: true, encoding: .utf8)
        defer {
            let marker = owner.appendingPathComponent("test-owner")
            if (try? String(contentsOf: marker, encoding: .utf8)) == token,
               let entries = try? FileManager.default.contentsOfDirectory(atPath: owner.path),
               Set(entries).isSubset(of: ["test-owner", "Viz60Media"]),
               let mediaEntries = try? FileManager.default.contentsOfDirectory(atPath: directory.path),
               Set(mediaEntries).isSubset(of: ["session.json"]) {
                try? FileManager.default.removeItem(at: owner)
            }
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        let store = SliceSessionStore(directory: directory)
        let owned = SliceSession(filename: "fixture.mp4", start: 0, end: 1, testProjectID: namespace)
        try store.save(owned)
        let original = try Data(contentsOf: store.metadata)
        let wrongDirectory = SliceSessionStore(directory: owner)
        do { _ = try wrongDirectory.load(); throw NSError(domain: "VizIsolationTest", code: 5) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        do { try wrongDirectory.save(owned); throw NSError(domain: "VizIsolationTest", code: 6) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        do {
            try store.save(SliceSession(filename: "other.mp4", start: 0, end: 1, testProjectID: UUID()))
            throw NSError(domain: "VizIsolationTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "Mismatched single-clip session was saved"])
        } catch {
            guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error }
        }
        guard try Data(contentsOf: store.metadata) == original else { throw CocoaError(.fileWriteUnknown) }
        let unexpected = SliceSession(filename: "other.mp4", start: 0, end: 1, testProjectID: UUID())
        try JSONEncoder().encode(unexpected).write(to: store.metadata, options: .atomic)
        let unexpectedBytes = try Data(contentsOf: store.metadata)
        do { _ = try store.load(); throw NSError(domain: "VizIsolationTest", code: 2) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        do { try store.save(owned); throw NSError(domain: "VizIsolationTest", code: 3) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        do { try store.verifyTestOwnership(); throw NSError(domain: "VizIsolationTest", code: 4) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        guard try Data(contentsOf: store.metadata) == unexpectedBytes else { throw CocoaError(.fileWriteUnknown) }
        // An unowned session must fail closed in a test namespace, while a
        // normal, non-test launch can still read the pre-guard format.
        let legacyBytes = Data(#"{"filename":"legacy.mp4","start":0,"end":1}"#.utf8)
        try legacyBytes.write(to: store.metadata, options: .atomic)
        do { _ = try store.load(); throw NSError(domain: "VizIsolationTest", code: 7) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        do { try store.save(owned); throw NSError(domain: "VizIsolationTest", code: 8) }
        catch { guard (error as NSError).code == CocoaError.fileWriteNoPermission.rawValue else { throw error } }
        guard try Data(contentsOf: store.metadata) == legacyBytes else { throw CocoaError(.fileWriteUnknown) }
        unsetenv(Viz60Storage.testKey)
        let legacy = try store.load()
        guard legacy.filename == "legacy.mp4", legacy.testProjectID == nil else { throw CocoaError(.fileReadCorruptFile) }
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(legacy)) as? [String: Any]
        guard encoded?["testProjectID"] == nil else { throw CocoaError(.fileWriteUnknown) }
        print("PASS single-clip test session rejects mismatched project ID")
    }
}
