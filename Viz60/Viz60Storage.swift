import Foundation

/// Test runs receive their own application-support subtree; normal launches keep
/// the existing project paths. Never fall back to user storage for malformed tests.
enum Viz60Storage {
    static let testKey = "VIZ60_UI_TEST_NAMESPACE"
    static var invalidTestConfiguration: Bool {
#if DEBUG
        let env = ProcessInfo.processInfo.environment
        let args = ProcessInfo.processInfo.arguments
        let declaredTest = Bundle.main.bundleIdentifier == "studio.viz.videoeditor.rewrite.uitest" || env[testKey] != nil || args.contains { $0.hasPrefix("-Viz60") }
        guard declaredTest else { return false }
        guard let value = env[testKey], UUID(uuidString: value) != nil else { return true }
#endif
        return false
    }
    static func directory(_ name: String) -> URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
#if DEBUG
        precondition(!invalidTestConfiguration, "Invalid test namespace; refusing to open user storage")
        if let value = ProcessInfo.processInfo.environment[testKey], let id = UUID(uuidString: value) {
            return root.appendingPathComponent("Viz60UITestRuns", isDirectory: true)
                .appendingPathComponent(id.uuidString, isDirectory: true)
                .appendingPathComponent(name, isDirectory: true)
        }
#endif
        return root.appendingPathComponent(name, isDirectory: true)
    }
}
