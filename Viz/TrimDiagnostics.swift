#if DEBUG
import Foundation
import QuartzCore

/// Opt-in trace of gesture inputs and layout targets. These events do not prove presentation.
@MainActor enum VizTrimDiagnostics {
    private static var events: [String] = []
    private static let outputQueue = DispatchQueue(label: "studio.viz.trim-diagnostics")
    private static let enabled = ProcessInfo.processInfo.arguments.contains("-VizTrimTrace")

    static func record(_ message: @autoclosure () -> String) {
        guard enabled, events.count < 10000 else { return }
        events.append(String(format: "%.6f", CACurrentMediaTime()) + " " + message())
    }

    static func flush() {
        guard enabled else { return }
        let data = Data((events.joined(separator: "\n") + "\n").utf8)
        let url = ProjectStore.root.appendingPathComponent("trim-interaction-trace.txt")
        outputQueue.async { try? data.write(to: url, options: .atomic) }
    }
}
#endif
