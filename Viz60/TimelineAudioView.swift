import SwiftUI

struct TimelineAudioView: View {
    let audio: ProjectAudio
    let pointsPerSecond: Double
    let selected: Bool
    let select: () -> Void
    let move: (Double) async -> Void
    let trim: (Bool, Double) async -> Void
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat = 0
    @State private var endOffset: CGFloat = 0
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7).fill(.purple.opacity(0.4))
            if selected {
                RoundedRectangle(cornerRadius: 7).stroke(VizWorkspaceStyle.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
            Text("Audio").font(.caption).allowsHitTesting(false)
            HStack(spacing: 0) {
                handle(start: true).offset(x: startOffset)
                Spacer(minLength: 0)
                handle(start: false).offset(x: endOffset)
            }
        }
        .frame(width: max(1, audio.duration.time.seconds * pointsPerSecond), height: 35)
        .offset(x: offset)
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
            .frame(width: 44, height: 44).contentShape(Rectangle())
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
