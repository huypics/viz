import SwiftUI

struct TimelineAudioView: View {
    let audio: ProjectAudio
    let pointsPerSecond: Double
    let move: (Double) async -> Void
    @State private var offset: CGFloat = 0
    var body: some View {
        Text("Audio")
            .font(.caption)
            .frame(width: max(1, audio.duration.time.seconds * pointsPerSecond), height: 35)
            .background(.purple.opacity(0.4), in: RoundedRectangle(cornerRadius: 7))
            .offset(x: offset)
            .gesture(DragGesture(minimumDistance: 5)
                .onChanged { offset = $0.translation.width }
                .onEnded { value in
                    let delta = Double(value.translation.width) / pointsPerSecond
                    Task { await move(delta); offset = 0 }
                })
            .accessibilityLabel("Audio, starts \(audio.timelineStart.time.seconds, specifier: "%.1f") seconds")
            .accessibilityIdentifier("timeline.audio.\(audio.id.uuidString)")
    }
}
