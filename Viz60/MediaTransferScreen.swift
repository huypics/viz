import SwiftUI
import PhotosUI
import CoreTransferable

struct MediaTransferScreen: View {
    let exporting: Bool
    let progress: Double
    var cancel: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fraction: Double { progress.isFinite ? min(1, max(0, progress)) : 0 }
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 28) {
                Image(systemName: exporting ? "arrow.up.to.line" : "arrow.down.to.line")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(VizWorkspaceStyle.accent)
                    .frame(width: 80, height: 80)
                    .background(VizWorkspaceStyle.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 24))
                    .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
                VStack(spacing: 12) {
                    Text(exporting ? "Đang xuất video" : "Đang nhập media")
                        .font(.system(size: 26, weight: .semibold))
                    Text("\(Int(fraction * 100))%")
                        .font(.system(size: 17, weight: .medium)).monospacedDigit()
                        .foregroundStyle(.secondary)
                    ProgressView(value: fraction)
                        .tint(VizWorkspaceStyle.accent)
                        .animation(reduceMotion ? nil : .linear(duration: 0.15), value: fraction)
                        .accessibilityIdentifier("timeline.transfer.progress")
                        .accessibilityValue("\(Int(fraction * 100))%")
                        .padding(.top, 8)
                }
                Text("Vui lòng không đóng hoặc chuyển sang app khác.")
                    .font(.system(size: 14)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).lineSpacing(4)
                    .accessibilityIdentifier("timeline.transfer.keepOpen")
            }.frame(maxWidth: 320).padding(.horizontal, 28)
            Spacer()
            if let cancel {
                Button("Hủy", action: cancel)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary).frame(minWidth: 100, minHeight: 48)
                    .accessibilityLabel(exporting ? "Cancel timeline export" : "Cancel import")
                    .accessibilityIdentifier(exporting ? "timeline.export.cancel" : "timeline.import.cancel")
                    .padding(.bottom, 48)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VizWorkspaceStyle.background.ignoresSafeArea())
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(exporting ? "timeline.transfer.export" : "timeline.transfer.import")
    }
}

/// Photos reports actual provider/iCloud transfer progress. The editor combines
/// this with its copy/validation/installation milestones for each selected item.
@MainActor final class PhotoTransferLoader: ObservableObject {
    @Published private(set) var fraction = 0.0
    private var transfer: Progress?
    private var updates: Task<Void, Never>?

    func load<T: Transferable>(_ item: PhotosPickerItem, type: T.Type) async throws -> T? {
        fraction = 0
        try Task.checkCancellation()
        defer { updates?.cancel(); updates = nil; transfer = nil }
        let value: T? = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let progress = item.loadTransferable(type: type) { result in continuation.resume(with: result) }
                transfer = progress
                if Task.isCancelled { progress.cancel() }
                updates = Task {
                    while !Task.isCancelled {
                        fraction = min(1, max(0, progress.fractionCompleted))
                        do { try await Task.sleep(for: .milliseconds(100)) } catch { break }
                    }
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.transfer?.cancel() }
        }
        try Task.checkCancellation()
        fraction = 1
        return value
    }
}
