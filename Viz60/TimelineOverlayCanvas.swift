import AVFoundation
import SwiftUI

/// Interactive controls use the same canvas coordinates as the compositor.
/// The actual content remains rendered by the shared video composition.
struct TimelineOverlayCanvas: View {
    @ObservedObject var model: TimelineEditorModel
    @Binding var selected: UUID?

    var body: some View {
        GeometryReader { proxy in
            if let canvas = model.project.canvas?.size, canvas.width > 0, canvas.height > 0 {
                let rect = AVMakeRect(aspectRatio: canvas, insideRect: CGRect(origin: .zero, size: proxy.size))
                let time = CMTime(seconds: max(0, model.playhead), preferredTimescale: 60000)
                // Put the selected controls last in the interaction tree as
                // well as above its siblings visually. This lets a layer chosen
                // from the timeline receive touches even when another overlaps.
                let layers = Array((model.project.overlays ?? []).enumerated()).sorted { left, right in
                    let l = left.element.id == selected
                    let r = right.element.id == selected
                    return l == r ? left.offset < right.offset : !l
                }
                ZStack(alignment: .topLeading) {
                    ForEach(layers, id: \.element.id) { index, layer in
                        if (layer.visible ?? true), CMTimeRange(start: layer.start.time, duration: layer.duration.time).containsTime(time),
                           let aspect = model.overlayAspect(layer) {
                            TimelineOverlayCanvasItem(layer: layer, aspect: aspect, canvas: rect,
                                                      selected: $selected, model: model)
                                // Selection changes only the transparent interaction
                                // controls' hit order, never the composited image order.
                                .zIndex(layer.id == selected ? Double((model.project.overlays ?? []).count) : Double(index))
                                .allowsHitTesting(selected == nil || layer.id == selected)
                                .accessibilityHidden(selected != nil && layer.id != selected)
                        }
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .coordinateSpace(name: "timeline.overlay.canvas")
            }
        }
    }
}

private struct TimelineOverlayCanvasItem: View {
    let layer: ProjectOverlay
    let aspect: CGFloat
    let canvas: CGRect
    @Binding var selected: UUID?
    @ObservedObject var model: TimelineEditorModel
    @State private var base: ProjectOverlay?
    @State private var draft: ProjectOverlay?
    @State private var committing = false

    private var shown: ProjectOverlay { draft ?? layer }
    private var width: CGFloat {
        canvas.width * shown.width * (shown.content == .text ? (shown.textScale ?? 1) : 1)
    }
    private var height: CGFloat { width * aspect }
    private var center: CGPoint { CGPoint(x: canvas.minX + canvas.width * shown.x, y: canvas.minY + canvas.height * shown.y) }
    private var isSelected: Bool { selected == layer.id }

    var body: some View {
        ZStack {
            Rectangle().fill(.clear).contentShape(Rectangle())
                .frame(width: max(44, width), height: max(44, height))
                .gesture(moveGesture)
                .onTapGesture { selected = layer.id }
                .accessibilityLabel("Select and move overlay")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { selected = layer.id }
                .accessibilityIdentifier("overlay.canvas.move.\(layer.id.uuidString)")
            if isSelected {
                Rectangle().stroke(.white, lineWidth: 1).frame(width: width, height: height).allowsHitTesting(false)
                handle("Resize overlay", identifier: "overlay.canvas.resize.\(layer.id.uuidString)", gesture: resizeGesture)
                    .offset(x: width / 2, y: height / 2)
                handle("Rotate overlay", identifier: "overlay.canvas.rotate.\(layer.id.uuidString)", gesture: rotateGesture)
                    .offset(y: -height / 2 - 18)
            }
        }
        .frame(width: max(44, width), height: max(44, height))
        .rotationEffect(.radians(shown.rotation))
        .position(center)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(layer.content == .text ? "Text overlay" : "Image overlay")
        .accessibilityValue("Position \(layer.x, specifier: "%.3f"), \(layer.y, specifier: "%.3f"); width \(layer.width, specifier: "%.3f"); rotation \(layer.rotation, specifier: "%.3f")")
        .accessibilityIdentifier("overlay.canvas.\(layer.id.uuidString)")
        .allowsHitTesting(!model.busy && !committing)
    }

    private func handle<G: Gesture>(_ label: String, identifier: String, gesture: G) -> some View {
        Circle().fill(.white).frame(width: 12, height: 12)
            .frame(width: 44, height: 44).contentShape(Rectangle())
            .highPriorityGesture(gesture)
            .accessibilityLabel(label).accessibilityIdentifier(identifier)
    }

    private func begin() -> ProjectOverlay {
        if let base { return base }
        selected = layer.id
        if model.player.rate != 0 { model.player.pause() }
        base = layer
        return layer
    }
    private func update(_ next: ProjectOverlay) {
        draft = next
        model.previewOverlayDraft(next)
    }
    private func finish() {
        guard let next = draft, let original = base else { base = nil; return }
        base = nil
        guard next != original else { draft = nil; return }
        committing = true
        Task {
            await model.setOverlay(next)
            draft = nil
            committing = false
        }
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named("timeline.overlay.canvas"))
            .onChanged { value in
                var next = begin()
                next.x = min(1, max(0, next.x + value.translation.width / canvas.width))
                next.y = min(1, max(0, next.y + value.translation.height / canvas.height))
                update(next)
            }
            .onEnded { _ in finish() }
    }
    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("timeline.overlay.canvas"))
            .onChanged { value in
                var next = begin()
                let delta = value.translation.width * cos(next.rotation) + value.translation.height * sin(next.rotation)
                let textScale = next.content == .text ? (next.textScale ?? 1) : 1
                next.width = min(2, max(0.02, next.width + delta / (canvas.width * textScale)))
                update(next)
            }
            .onEnded { _ in finish() }
    }
    private var rotateGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("timeline.overlay.canvas"))
            .onChanged { value in
                var next = begin()
                let pivot = CGPoint(x: canvas.minX + canvas.width * next.x, y: canvas.minY + canvas.height * next.y)
                let start = atan2(value.startLocation.y - pivot.y, value.startLocation.x - pivot.x)
                let current = atan2(value.location.y - pivot.y, value.location.x - pivot.x)
                next.rotation += current - start
                update(next)
            }
            .onEnded { _ in finish() }
    }
}
