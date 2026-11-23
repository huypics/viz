import Foundation

/// A catalog owns every directory it creates. Legacy timeline storage is never migrated or deleted implicitly.
struct VizProjectCatalog {
    struct Entry: Codable, Identifiable, Hashable {
        let id: UUID
        var name: String
        var modified: Date
        var createdAt: Date? = nil
    }
    let root: URL
    private let fm = FileManager.default
    private let catalogFile = "project-info.json"
    init(root: URL = Viz60Storage.directory("Viz60Projects")) { self.root = root }
    func directory(for id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }
    private func ensureOwned(_ id: UUID) throws -> URL {
        let dir = directory(for: id)
        guard dir.standardizedFileURL.deletingLastPathComponent() == root.standardizedFileURL,
              dir.lastPathComponent == id.uuidString else { throw CocoaError(.fileWriteNoPermission) }
        let values = try dir.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
        guard values.isDirectory == true, values.isSymbolicLink != true else { throw CocoaError(.fileWriteNoPermission) }
        let info = try read(id)
        guard info.id == id else { throw CocoaError(.fileReadCorruptFile) }
        return dir
    }
    func read(_ id: UUID) throws -> Entry {
        let file = directory(for: id).appendingPathComponent(catalogFile)
        let item = try JSONDecoder().decode(Entry.self, from: Data(contentsOf: file))
        guard item.id == id else { throw CocoaError(.fileReadCorruptFile) }
        return item
    }
    func list() throws -> [Entry] {
        guard fm.fileExists(atPath: root.path) else { return [] }
        let contents = try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        return try contents.map { url in
            guard let id = UUID(uuidString: url.lastPathComponent) else { throw CocoaError(.fileReadCorruptFile) }
            _ = try ensureOwned(id)
            var entry = try read(id)
            if entry.createdAt == nil {
                entry.createdAt = try url.resourceValues(forKeys: [.creationDateKey]).creationDate
            }
            let timeline = directory(for: id).appendingPathComponent("timeline.json")
            if let date = try timeline.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate { entry.modified = max(entry.modified, date) }
            return entry
        }.sorted { $0.modified > $1.modified }
    }
    private func write(_ entry: Entry) throws {
        let data = try JSONEncoder().encode(entry)
        try data.write(to: directory(for: entry.id).appendingPathComponent(catalogFile), options: .atomic)
    }
    /// Assemble outside the visible catalog, then publish with one rename.
    /// Interrupted work never appears as a valid, partially copied project.
    private func assemble(_ entry: Entry, project: TimelineProject, copying source: URL?) throws {
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let stagingRoot = root.deletingLastPathComponent().appendingPathComponent("Viz60ProjectStaging", isDirectory: true)
        try fm.createDirectory(at: stagingRoot, withIntermediateDirectories: true)
        let staging = stagingRoot.appendingPathComponent(entry.id.uuidString, isDirectory: true)
        let target = directory(for: entry.id)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        do {
            if let source {
                for file in try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey]) {
                    if file.lastPathComponent == catalogFile || file.lastPathComponent == "timeline.json" { continue }
                    let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                    guard values.isRegularFile == true, values.isSymbolicLink != true else { throw CocoaError(.fileReadUnsupportedScheme) }
                    try fm.copyItem(at: file, to: staging.appendingPathComponent(file.lastPathComponent))
                }
            }
            try JSONEncoder().encode(project).write(to: staging.appendingPathComponent("timeline.json"), options: .atomic)
            try JSONEncoder().encode(entry).write(to: staging.appendingPathComponent(catalogFile), options: .atomic)
            try fm.moveItem(at: staging, to: target)
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }
    func create(name: String) throws -> Entry {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
        let now = Date()
        let item = Entry(id: UUID(), name: name, modified: now, createdAt: now)
        var project = TimelineProject(); project.id = item.id
        try assemble(item, project: project, copying: nil)
        return item
    }
    /// Creates a project without collecting a name; the catalog name remains an internal legacy field.
    func createUntitled() throws -> Entry {
        try create(name: "Project")
    }
    func rename(_ id: UUID, to name: String) throws {
        _ = try ensureOwned(id)
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
        var item = try read(id); item.name = value; item.modified = Date(); try write(item)
    }
    func duplicate(_ id: UUID) throws -> Entry {
        let source = try ensureOwned(id)
        var copy = try TimelineProjectStore(directory: source).load()
        let files = copy.clips.flatMap { [$0.filename] + ($0.originalImage.map { [$0] } ?? []) }
            + copy.audio.map(\.filename)
            + (copy.overlays ?? []).filter { $0.content == .image }.map(\.value)
        for name in files {
            guard !name.isEmpty, name == URL(fileURLWithPath: name).lastPathComponent else { throw CocoaError(.fileReadCorruptFile) }
            let file = source.appendingPathComponent(name)
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else { throw CocoaError(.fileReadNoSuchFile) }
        }
        let now = Date()
        let entry = Entry(id: UUID(), name: "Project", modified: now, createdAt: now)
        copy.id = entry.id
        try assemble(entry, project: copy, copying: source)
        return entry
    }
    func delete(_ id: UUID) throws { try fm.removeItem(at: ensureOwned(id)) }
}
