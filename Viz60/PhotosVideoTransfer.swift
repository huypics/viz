import Foundation
import CoreTransferable
import UniformTypeIdentifiers

/// Photos file representations are copied while the provider URL is valid.
/// The caller removes this staging copy after importing into app-owned storage.
struct PhotosVideoTransfer: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copy(received.file, fallbackExtension: "mov")
        }
        FileRepresentation(contentType: .quickTimeMovie) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copy(received.file, fallbackExtension: "mov")
        }
        FileRepresentation(contentType: .mpeg4Movie) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copy(received.file, fallbackExtension: "mp4")
        }
        FileRepresentation(contentType: .video) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copy(received.file, fallbackExtension: "mov")
        }
    }

    private static func copy(_ source: URL, fallbackExtension: String) throws -> PhotosVideoTransfer {
        let ext = source.pathExtension.isEmpty ? fallbackExtension : source.pathExtension
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("photo-import-" + UUID().uuidString).appendingPathExtension(ext)
        let accessed = source.startAccessingSecurityScopedResource()
        defer { if accessed { source.stopAccessingSecurityScopedResource() } }
        do {
            try Task.checkCancellation()
            try FileManager.default.copyItem(at: source, to: destination)
            try Task.checkCancellation()
            return PhotosVideoTransfer(url: destination)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }
}

/// Copy the provider's original file while Photos still owns its temporary URL.
struct PhotosImageTransfer: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .heic) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copyOriginal(received.file, fallbackExtension: "heic")
        }
        FileRepresentation(contentType: .heif) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copyOriginal(received.file, fallbackExtension: "heif")
        }
        FileRepresentation(contentType: .image) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            try copyOriginal(received.file, fallbackExtension: "image")
        }
    }

    private static func copyOriginal(_ source: URL, fallbackExtension: String) throws -> PhotosImageTransfer {
        let ext = source.pathExtension.isEmpty ? fallbackExtension : source.pathExtension
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("photo-import-" + UUID().uuidString).appendingPathExtension(ext)
        let accessed = source.startAccessingSecurityScopedResource()
        defer { if accessed { source.stopAccessingSecurityScopedResource() } }
        do {
            try Task.checkCancellation()
            try FileManager.default.copyItem(at: source, to: destination)
            try Task.checkCancellation()
            return PhotosImageTransfer(url: destination)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }
}
