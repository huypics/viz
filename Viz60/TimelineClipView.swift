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
    private var minimumSourceDuration: Double { 0.1 * clip.playbackRate }
    private var liveLeftDelta: Double {
        min(max(Double(leftDelta) * secondsPerPoint * clip.playbackRate, -clip.start.time.seconds),
            clip.duration.time.seconds - minimumSourceDuration)
    }
    private var liveRightDelta: Double {
        max(Double(rightDelta) * secondsPerPoint * clip.playbackRate,
            minimumSourceDuration - clip.duration.time.seconds)
    }
    private var liveWidth: CGFloat {
        max(1, CGFloat((clip.duration.time.seconds + liveRightDelta - liveLeftDelta) / clip.playbackRate / secondsPerPoint))
    }
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7).fill(selected ? VizWorkspaceStyle.accent.opacity(0.20) : VizWorkspaceStyle.surface.opacity(0.42))
            TimelineThumbnailStrip(url: sourceURL,
                                   start: clip.originalImage == nil ? CMTime(seconds: max(0, clip.start.time.seconds + liveLeftDelta), preferredTimescale: 60000) : .zero,
                                   duration: clip.originalImage == nil ? CMTime(seconds: max(minimumSourceDuration, clip.duration.time.seconds + liveRightDelta - liveLeftDelta), preferredTimescale: 60000) : CMTime(seconds: 3, preferredTimescale: 600),
                   phase: clip.originalImage == nil ? -liveLeftDelta / max(clip.duration.time.seconds, 0.1) : 0)
                .clipShape(RoundedRectangle(cornerRadius: 7))
            if liveWidth >= 58 {
                Text("\(max(0.1, clip.timelineDuration.seconds + Double(rightDelta - leftDelta) * secondsPerPoint), specifier: "%.1f") s")
                    .font(.system(size: 10, weight: .semibold, design: .rounded)).monospacedDigit()
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(.black.opacity(0.68), in: Capsule())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.leading, 7).allowsHitTesting(false).accessibilityHidden(true)
            }
            if selected { RoundedRectangle(cornerRadius: 7).stroke(VizWorkspaceStyle.accent, lineWidth: 2).padding(1).allowsHitTesting(false) }
            if targeted { Rectangle().fill(VizWorkspaceStyle.accent).frame(width: 3).frame(maxWidth: .infinity, alignment: .leading).allowsHitTesting(false) }
            if selected {
                HStack(spacing: 0) {
                    handle(start: true)
                    Spacer(minLength: 0)
                    handle(start: false)
                }
            }
        }
        .frame(width: liveWidth, height: 41)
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
        RoundedRectangle(cornerRadius: 3).fill(VizWorkspaceStyle.accent).frame(width: 4, height: 30)
            // The two targets must remain inside short clips; two fixed 44 pt
            // views overflow the clip and can send a trim to its neighbor.
            .frame(width: min(44, max(1, width / 2)), height: 44,
                   alignment: start ? .leading : .trailing)
            .offset(x: start ? leftDelta : 0).contentShape(Rectangle())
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
