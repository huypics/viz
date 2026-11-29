import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Save the finished movie through iOS Files without a persistent share row.
struct VideoExportFilePicker: UIViewControllerRepresentable {
    let url: URL
    let finished: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finished: finished) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        var exportURL = url
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("VizExport-" + UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd HH.mm"
            let destination = folder.appendingPathComponent("Viz " + formatter.string(from: Date())).appendingPathExtension(url.pathExtension)
            // Export output is immutable. A second name on the same volume
            // avoids copying a potentially multi-GB movie on the main thread.
            do { try FileManager.default.linkItem(at: url, to: destination) }
            catch { try FileManager.default.copyItem(at: url, to: destination) }
            exportURL = destination
            context.coordinator.stagedDirectory = folder
        } catch { try? FileManager.default.removeItem(at: folder) }
        let picker = UIDocumentPickerViewController(forExporting: [exportURL], asCopy: true)
        picker.title = "Save video"
        picker.view.accessibilityIdentifier = "timeline.export.filePicker"
        picker.delegate = context.coordinator
        picker.shouldShowFileExtensions = true
        return picker
    }
    func updateUIViewController(_ viewController: UIDocumentPickerViewController, context: Context) { }
    static func dismantleUIViewController(_ viewController: UIDocumentPickerViewController, coordinator: Coordinator) {
        if let folder = coordinator.stagedDirectory { try? FileManager.default.removeItem(at: folder) }
    }
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var stagedDirectory: URL?
        let finished: () -> Void
        init(finished: @escaping () -> Void) { self.finished = finished }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finished() }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { finished() }
    }
}
