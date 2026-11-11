import SwiftUI

/// Shared transaction controls for sheets that support an editor draft.
struct EditingSheetActions: ToolbarContent {
    let cancel: () -> Void
    let apply: () -> Void
    var canApply = true

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: cancel) { VizIcon(.x, size: 20).frame(width: 44, height: 44) }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Cancel", table: "Viz29"))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: apply) { VizIcon(.check, size: 20).foregroundStyle(canApply ? VizColors.accent : VizColors.disabled).frame(width: 44, height: 44) }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Apply", table: "Viz29"))
                .disabled(!canApply)
        }
    }
}
