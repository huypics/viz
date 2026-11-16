import SwiftUI

/// All timeline rows share the same time axis. The half-viewport margins
/// allow both endpoints to reach the fixed center playhead.
struct CenteredTimelineViewport<Content: View>: View {
    let time: Double
    let duration: Double
    let pointsPerSecond: Double
    let contentHeight: CGFloat
    let onSeek: (Double) -> Void
    let onZoom: (Double) -> Void
    let onTrackingChanged: (Bool) -> Void
    let onViewportWidth: (CGFloat) -> Void
    let content: Content
    @State private var position = ScrollPosition(x: 0)
    @State private var userScrolling = false
    @State private var horizontalTracking = false
    @State private var verticalOffset: CGFloat = 0
    @State private var rulerStart: Double?
    @GestureState private var rulerTouch = false
    @GestureState private var pinchActive = false
    @State private var pinchStart: Double?

    init(time: Double, duration: Double, pointsPerSecond: Double, contentHeight: CGFloat,
         onSeek: @escaping (Double) -> Void, onZoom: @escaping (Double) -> Void,
         onTrackingChanged: @escaping (Bool) -> Void,
         onViewportWidth: @escaping (CGFloat) -> Void,
         @ViewBuilder content: () -> Content) {
        self.time = time; self.duration = duration; self.pointsPerSecond = pointsPerSecond
        self.contentHeight = contentHeight; self.onSeek = onSeek; self.onZoom = onZoom; self.onTrackingChanged = onTrackingChanged
        self.onViewportWidth = onViewportWidth; self.content = content()
    }
    var body: some View {
        GeometryReader { geometry in
            ScrollView([.horizontal, .vertical]) {
                content
                    .frame(width: max(1, duration * pointsPerSecond), height: max(contentHeight, geometry.size.height), alignment: .topLeading)
                    .padding(.horizontal, geometry.size.width / 2)
            }
            .onAppear { onViewportWidth(geometry.size.width) }
            .onChange(of: geometry.size.width) { _, width in onViewportWidth(width) }
            .scrollIndicators(.hidden, axes: .horizontal)
            .scrollIndicators(.visible, axes: .vertical)
            .accessibilityIdentifier("timeline.centeredScroll")
            .accessibilityHint("Scroll vertically to reveal additional tracks.")
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase in
                // A touch that becomes a tap must not pause playback.
                let active = phase == .interacting || phase == .decelerating
                userScrolling = active
                if !active && horizontalTracking {
                    horizontalTracking = false
                    onTrackingChanged(false)
                }
            }
            .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { old, current in
                verticalOffset = max(0, current.y)
                guard userScrolling, pinchStart == nil, pointsPerSecond > 0, abs(current.x - old.x) > 0.1 else { return }
                if !horizontalTracking {
                    horizontalTracking = true
                    onTrackingChanged(true)
                }
                onSeek(min(max(0, Double(current.x) / pointsPerSecond), max(0, duration)))
            }
            .onChange(of: time) { _, value in
                if !userScrolling { position.scrollTo(point: CGPoint(x: max(0, min(duration, value)) * pointsPerSecond, y: verticalOffset)) }
            }
            .onChange(of: pointsPerSecond) { _, value in
                if !userScrolling || pinchStart != nil { position.scrollTo(point: CGPoint(x: max(0, min(duration, time)) * value, y: verticalOffset)) }
            }
            .simultaneousGesture(MagnifyGesture()
                .updating($pinchActive) { _, active, _ in active = true }
                .onChanged { value in
                    if pinchStart == nil { pinchStart = pointsPerSecond }
                    guard let initial = pinchStart else { return }
                    onZoom(min(100, max(25, initial * Double(value.magnification))))
                }
                .onEnded { _ in pinchStart = nil })
            .onChange(of: pinchActive) { _, active in
                if !active { pinchStart = nil }
            }
            // Reserve space for the ruler. Drawing it over the scroll area
            // lets vertically scrolled tracks sit underneath its drag target.
            .padding(.top, 20)
            .overlay(alignment: .top) {
                ZStack {
                    Color.black.opacity(0.6)
                    Canvas { context, size in
                        let step = max(1, pointsPerSecond)
                        let phase = (max(0, time) * pointsPerSecond).truncatingRemainder(dividingBy: step)
                        let first = size.width / 2 - phase
                        var ticks = Path()
                        for index in -Int(size.width / step + 2)...Int(size.width / step + 2) {
                            let x = first + Double(index) * step
                            if x >= 0 && x <= size.width { ticks.move(to: CGPoint(x: x, y: 7)); ticks.addLine(to: CGPoint(x: x, y: 13)) }
                        }
                        context.stroke(ticks, with: .color(.white.opacity(0.55)), lineWidth: 1)
                    }.allowsHitTesting(false)
                }
                .frame(height: 20)
                .contentShape(Rectangle())
                .accessibilityLabel("Timeline scrub strip")
                .accessibilityHint("Drag horizontally to seek. Use the playhead slider for precise accessibility adjustment.")
                .accessibilityIdentifier("timeline.ruler")
                .gesture(DragGesture(minimumDistance: 1)
                    .updating($rulerTouch) { _, state, _ in state = true }
                    .onChanged { value in
                        if rulerStart == nil { rulerStart = time; onTrackingChanged(true) }
                        guard let initial = rulerStart, pointsPerSecond > 0 else { return }
                        let target = min(max(0, initial - value.translation.width / pointsPerSecond), max(0, duration))
                        position.scrollTo(point: CGPoint(x: target * pointsPerSecond, y: verticalOffset))
                        onSeek(target)
                    }
                    .onEnded { _ in rulerStart = nil; onTrackingChanged(false) })
            }
            .onChange(of: rulerTouch) { _, active in
                if !active, rulerStart != nil { rulerStart = nil; onTrackingChanged(false) }
            }
        }
    }
}
