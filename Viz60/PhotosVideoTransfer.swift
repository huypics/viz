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
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("photo-import-" + UUID().uuidString)
                .appendingPathExtension(ext)
            do {
                try Task.checkCancellation()
                try FileManager.default.copyItem(at: received.file, to: destination)
                try Task.checkCancellation()
                return PhotosVideoTransfer(url: destination)
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        }
    }
}

/// Copy the provider's original file while Photos still owns its temporary URL.
struct PhotosImageTransfer: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .image) { value in
            SentTransferredFile(value.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "image" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("photo-import-" + UUID().uuidString).appendingPathExtension(ext)
            do {
                try Task.checkCancellation()
                try FileManager.default.copyItem(at: received.file, to: destination)
                try Task.checkCancellation()
                return PhotosImageTransfer(url: destination)
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        }
    }
}
