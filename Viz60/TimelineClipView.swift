import SwiftUI
import UniformTypeIdentifiers
import CoreMedia

struct TimelineClipView: View {
    let clip: ProjectClip
    let sourceURL: URL
    let index: Int
    let width: CGFloat
    let selected: Bool
    let select: () -> Void
    let reorder: (UUID) -> Void
    let trim: (Bool, Double) async -> Void
    @State private var targeted = false
    @State private var leftDelta: CGFloat = 0
    @State private var rightDelta: CGFloat = 0
    private var secondsPerPoint: Double { clip.timelineDuration.seconds / max(width, 1) }
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(selected ? VizWorkspaceStyle.accent.opacity(0.30) : VizWorkspaceStyle.surface)
            TimelineThumbnailStrip(url: sourceURL,
                                   start: clip.originalImage == nil ? clip.start.time : .zero,
                                   duration: clip.originalImage == nil ? clip.duration.time : CMTime(seconds: 3, preferredTimescale: 600))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            Text("\(max(0.1, clip.timelineDuration.seconds + Double(rightDelta - leftDelta) * secondsPerPoint), specifier: "%.1f") s")
                .font(.caption2.weight(.semibold)).monospacedDigit()
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(.black.opacity(0.65), in: Capsule())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(5).allowsHitTesting(false).accessibilityHidden(true)
            if selected { RoundedRectangle(cornerRadius: 8).stroke(VizWorkspaceStyle.accent, lineWidth: 2).allowsHitTesting(false) }
            if targeted { Rectangle().fill(VizWorkspaceStyle.accent).frame(width: 3).frame(maxWidth: .infinity, alignment: .leading).allowsHitTesting(false) }
            if selected {
                HStack(spacing: 0) {
                    handle(start: true).offset(x: leftDelta)
                    Spacer(minLength: 0)
                    handle(start: false).offset(x: rightDelta)
                }
            }
        }
        .frame(width: width, height: 70)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .onTapGesture(perform: select)
        .draggable(clip.id.uuidString)
        .dropDestination(for: String.self) { values, _ in
            guard let value = values.first, let id = UUID(uuidString: value), id != clip.id else { return false }
            reorder(id); return true
        } isTargeted: { targeted = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Clip \(index + 1), \(clip.timelineDuration.seconds, specifier: "%.1f") seconds")
        .accessibilityIdentifier("timeline.clip.\(clip.id.uuidString)")
        .accessibilityAddTraits(.isButton)
    }
    private func handle(start: Bool) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(VizWorkspaceStyle.accent).frame(width: 5, height: 42)
            // The two targets must remain inside short clips; two fixed 44 pt
            // views overflow the clip and can send a trim to its neighbor.
            .frame(width: min(44, max(1, width / 2)), height: 70).contentShape(Rectangle())
            // A trim begins on a dedicated edge target. Give it precedence
            // over the enclosing timeline's horizontal scroll gesture.
            .highPriorityGesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in if start { leftDelta = value.translation.width } else { rightDelta = value.translation.width } }
                .onEnded { value in
                    let delta = Double(value.translation.width) * secondsPerPoint
                    Task { await trim(start, delta); leftDelta = 0; rightDelta = 0 }
                })
            .accessibilityLabel(start ? "Trim clip start" : "Trim clip end")
            .accessibilityIdentifier(start ? "timeline.trim.start" : "timeline.trim.end")
    }
}
