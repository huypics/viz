import SwiftUI
import UIKit

struct TimelineCaptionTrack: View {
    let cues: [ProjectOverlay]
    let pointsPerSecond: Double
    let width: Double
    let select: (ProjectOverlay) -> Void

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 8).fill(.indigo.opacity(0.16))
            ForEach(cues) { cue in
                let x = max(0, cue.start.time.seconds * pointsPerSecond)
                let cueWidth = max(22, cue.duration.time.seconds * pointsPerSecond)
                Text(cue.value)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .lineLimit(1).truncationMode(.tail)
                    .padding(.horizontal, 6)
                    .frame(width: cueWidth, height: 28, alignment: .center)
                    .background(.indigo.opacity(0.72), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .offset(x: x)
                    .contentShape(Rectangle())
                    .onTapGesture { select(cue) }
                    .accessibilityLabel("Caption: \(cue.value)")
                    .accessibilityIdentifier("timeline.caption.\(cue.id.uuidString)")
            }
        }
        .frame(width: width, height: 36)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Caption track")
    }
}

/// A visual layer's timeline gesture commits a single project edit at release.
struct TimelineOverlayTrack: View {
    let overlay: ProjectOverlay
    let sourceURL: URL?
    let pointsPerSecond: Double
    var selected = false
    let select: () -> Void
    let move: (Double) async -> Void
    let trim: (Bool, Double) async -> Void
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat = 0
    @State private var endOffset: CGFloat = 0
    @State private var thumbnail: UIImage?
#if DEBUG
    @State private var trace = "idle"
#endif
    private var liveStartDelta: Double {
        min(max(Double(startOffset) / pointsPerSecond, -overlay.start.time.seconds), overlay.duration.time.seconds - 0.1)
    }
    private var liveDuration: Double {
        max(0.1, overlay.duration.time.seconds + Double(endOffset) / pointsPerSecond - liveStartDelta)
    }
    private var trackWidth: CGFloat { max(1, liveDuration * pointsPerSecond) }
    private var handleWidth: CGFloat { min(44, max(1, trackWidth / 3)) }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7).fill(.teal.opacity(0.5))
            if overlay.content == .image, let thumbnail {
                Image(uiImage: thumbnail).resizable().scaledToFill().frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
            } else {
                Text(overlay.content == .text ? overlay.value : "▧")
                    .font(.system(size: overlay.content == .text ? 11 : 18, weight: .medium, design: .rounded))
                    .lineLimit(1).allowsHitTesting(false)
            }
            if selected {
                RoundedRectangle(cornerRadius: 7).stroke(VizWorkspaceStyle.accent, lineWidth: 2)
                    .padding(1).allowsHitTesting(false)
            }
            HStack(spacing: 0) {
                handle(start: true)
                Color.clear.contentShape(Rectangle())
                    .highPriorityGesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                        .onChanged { value in
                            if abs(value.translation.width) > 5 { offset = value.translation.width }
                        }
                        .onEnded { value in
                            if abs(value.translation.width) <= 5 && abs(value.translation.height) <= 5 {
                                offset = 0; select()
                            } else {
                                let delta = Double(value.translation.width) / pointsPerSecond
                                Task { await move(delta); offset = 0 }
                            }
                        })
                handle(start: false)
            }
        }
        .frame(width: trackWidth, height: 36)
        .offset(x: offset + CGFloat(liveStartDelta) * pointsPerSecond)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(overlay.content == .text ? "Text overlay" : "Image overlay")
        .accessibilityValue("Start \(overlay.start.time.seconds, specifier: "%.3f") seconds, duration \(overlay.duration.time.seconds, specifier: "%.3f") seconds")
        .accessibilityIdentifier("timeline.overlay.\(overlay.id.uuidString)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .task(id: sourceURL) {
            guard overlay.content == .image, let sourceURL else { thumbnail = nil; return }
            thumbnail = UIImage(contentsOfFile: sourceURL.path)
        }
#if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.arguments.contains("-Viz60OverlayTrace") {
                Text(trace).font(.system(size: 1)).frame(width: 1, height: 1).allowsHitTesting(false).accessibilityIdentifier("overlay.gesture.trace")
            }
        }
#endif
    }
    private func handle(start: Bool) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(.white.opacity(0.9)).frame(width: 4, height: 23)
            .frame(width: handleWidth, height: 44).contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if start { startOffset = value.translation.width } else { endOffset = value.translation.width }
#if DEBUG
                    trace = "change \(value.translation.width)"
#endif
                }
                .onEnded { value in
                    let delta = Double(value.translation.width) / pointsPerSecond
#if DEBUG
                    trace = "end \(delta)"
#endif
                    Task {
                        await trim(start, delta); startOffset = 0; endOffset = 0
#if DEBUG
                        trace = "returned \(delta)"
#endif
                    }
                })
            .accessibilityLabel(start ? "Trim overlay start" : "Trim overlay end")
            .accessibilityIdentifier(start ? "overlay.trim.start.\(overlay.id.uuidString)" : "overlay.trim.end.\(overlay.id.uuidString)")
    }
}
