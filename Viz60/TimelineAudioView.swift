import SwiftUI

struct TimelineAudioView: View {
    let audio: ProjectAudio
    let pointsPerSecond: Double
    let timelineDuration: Double
    let selected: Bool
    let select: () -> Void
    let move: (Double) async -> Void
    let trim: (Bool, Double) async -> Void
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat = 0
    @State private var endOffset: CGFloat = 0
    private var liveStartDelta: Double {
        min(max(Double(startOffset) / pointsPerSecond, max(-audio.sourceStart.time.seconds, -audio.timelineStart.time.seconds)), audio.duration.time.seconds - 0.1)
    }
    private var liveEndDelta: Double {
        let available = max(0, timelineDuration - audio.timelineStart.time.seconds - audio.duration.time.seconds)
        return min(max(Double(endOffset) / pointsPerSecond, 0.1 - audio.duration.time.seconds), available)
    }
    private var trackWidth: CGFloat { max(1, CGFloat(audio.duration.time.seconds + liveEndDelta - liveStartDelta) * pointsPerSecond) }
    private var handleWidth: CGFloat { min(44, max(1, trackWidth / 2)) }
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7).fill(.purple.opacity(0.4))
            if selected {
                RoundedRectangle(cornerRadius: 7).stroke(VizWorkspaceStyle.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
            Text("Audio").font(.caption).allowsHitTesting(false)
            HStack(spacing: 0) {
                handle(start: true)
                Spacer(minLength: 0)
                handle(start: false)
            }
        }
        .frame(width: trackWidth, height: 36)
        .offset(x: offset + CGFloat(liveStartDelta) * pointsPerSecond)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .global)
            .onChanged { offset = $0.translation.width }
            .onEnded { value in
                let delta = Double(value.translation.width) / pointsPerSecond
                Task { await move(delta); offset = 0 }
            })
        .simultaneousGesture(TapGesture().onEnded { select() })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Audio, starts \(audio.timelineStart.time.seconds, specifier: "%.1f") seconds, duration \(audio.duration.time.seconds, specifier: "%.1f") seconds")
        .accessibilityValue("Start \(audio.timelineStart.time.seconds, specifier: "%.3f") seconds, source \(audio.sourceStart.time.seconds, specifier: "%.3f") seconds, duration \(audio.duration.time.seconds, specifier: "%.3f") seconds")
        .accessibilityIdentifier("timeline.audio.\(audio.id.uuidString)")
        .accessibilityAddTraits(.isButton)
    }
    private func handle(start: Bool) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(.white.opacity(0.9)).frame(width: 4, height: 23)
            .frame(width: handleWidth, height: 36, alignment: start ? .leading : .trailing).contentShape(Rectangle())
            // Edge drags edit this clip rather than scroll the shared timeline.
            .highPriorityGesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in if start { startOffset = value.translation.width } else { endOffset = value.translation.width } }
                .onEnded { value in
                    let delta = Double(value.translation.width) / pointsPerSecond
                    Task { await trim(start, delta); startOffset = 0; endOffset = 0 }
                })
            .accessibilityLabel(start ? "Trim audio start" : "Trim audio end")
            .accessibilityIdentifier(start ? "timeline.audio.trim.start" : "timeline.audio.trim.end")
    }
}
