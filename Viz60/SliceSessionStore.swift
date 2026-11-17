import Foundation

struct SliceSession: Codable, Equatable {
    let filename: String
    let start: Double
    let end: Double
    /// Present only for disposable UI-test sessions; older sessions remain readable.
    let testProjectID: UUID?
}

struct SliceSessionStore {
    let directory: URL
    var metadata: URL { directory.appendingPathComponent("session.json") }

    func verifyTestOwnership() throws {
#if DEBUG
        if let namespace = ProcessInfo.processInfo.environment[Viz60Storage.testKey] {
            guard !Viz60Storage.invalidTestConfiguration, let expected = UUID(uuidString: namespace),
                  directory.standardizedFileURL == Viz60Storage.directory("Viz60Media").standardizedFileURL else {
                throw CocoaError(.fileWriteNoPermission)
            }
            if FileManager.default.fileExists(atPath: metadata.path) {
                let saved = try JSONDecoder().decode(SliceSession.self, from: Data(contentsOf: metadata))
                guard saved.testProjectID == expected else { throw CocoaError(.fileWriteNoPermission) }
            }
        }
#endif
    }

    func load() throws -> SliceSession {
        try verifyTestOwnership()
        return try JSONDecoder().decode(SliceSession.self, from: Data(contentsOf: metadata))
    }

    func save(_ session: SliceSession) throws {
        try verifyTestOwnership()
#if DEBUG
        if let namespace = ProcessInfo.processInfo.environment[Viz60Storage.testKey] {
            guard let expected = UUID(uuidString: namespace), session.testProjectID == expected else {
                throw CocoaError(.fileWriteNoPermission)
            }
        }
#endif
        try JSONEncoder().encode(session).write(to: metadata, options: .atomic)
    }
}
