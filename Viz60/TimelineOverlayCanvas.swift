import AVFoundation
import SwiftUI
import UIKit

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
            OverlayMoveControl(id: layer.id, select: { selected = layer.id }, move: move, end: finish, cancel: cancel)
                .frame(width: max(44, width), height: max(44, height))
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

    private func cancel() {
        if let original = base { model.previewOverlayDraft(original) }
        base = nil
        draft = nil
    }

    private func move(_ translation: CGSize) {
        var next = begin()
        next.x = min(1, max(0, next.x + translation.width / canvas.width))
        next.y = min(1, max(0, next.y + translation.height / canvas.height))
        update(next)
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

/// The canvas move surface is a real accessible control; the video content is
/// still rendered only by the shared compositor.
private struct OverlayMoveControl: UIViewRepresentable {
    let id: UUID
    let select: () -> Void
    let move: (CGSize) -> Void
    let end: () -> Void
    let cancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .custom)
        button.backgroundColor = .clear
        button.accessibilityLabel = "Select and move overlay"
        button.accessibilityIdentifier = "overlay.canvas.move.\(id.uuidString)"
        button.addTarget(context.coordinator, action: #selector(Coordinator.tap), for: .touchUpInside)
        button.addGestureRecognizer(UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:))))
        return button
    }
    func updateUIView(_ uiView: UIButton, context: Context) { context.coordinator.parent = self }

    final class Coordinator: NSObject {
        var parent: OverlayMoveControl
        init(_ parent: OverlayMoveControl) { self.parent = parent }
        @objc func tap() { parent.select() }
        @objc func pan(_ gesture: UIPanGestureRecognizer) {
            switch gesture.state {
            case .began, .changed:
                let value = gesture.translation(in: gesture.view?.window)
                parent.move(CGSize(width: value.x, height: value.y))
            case .ended: parent.end()
            case .cancelled, .failed: parent.cancel()
            default: break
            }
        }
    }
}
