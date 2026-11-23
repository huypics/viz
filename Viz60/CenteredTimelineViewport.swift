import SwiftUI

/// All timeline rows share the same time axis. The half-viewport margins
/// allow both endpoints to reach the fixed center playhead.
struct CenteredTimelineViewport<Content: View>: View {
    let time: Double
    let duration: Double
    let pointsPerSecond: Double
    let contentHeight: CGFloat
    var allowsVerticalScroll = false
    var contentTrailingWidth: CGFloat = 0
    let onSeek: (Double) -> Void
    let onZoom: (Double) -> Void
    let onTrackingChanged: (Bool) -> Void
    let onViewportWidth: (CGFloat) -> Void
    let onVerticalOffset: (CGFloat) -> Void
    let onBlankTap: () -> Void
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
         allowsVerticalScroll: Bool = false,
         onSeek: @escaping (Double) -> Void, onZoom: @escaping (Double) -> Void,
         onTrackingChanged: @escaping (Bool) -> Void,
         onViewportWidth: @escaping (CGFloat) -> Void,
         onVerticalOffset: @escaping (CGFloat) -> Void = { _ in },
         onBlankTap: @escaping () -> Void = {},
         contentTrailingWidth: CGFloat = 0,
         @ViewBuilder content: () -> Content) {
        self.time = time; self.duration = duration; self.pointsPerSecond = pointsPerSecond
        self.contentHeight = contentHeight; self.onSeek = onSeek; self.onZoom = onZoom; self.onTrackingChanged = onTrackingChanged
        self.allowsVerticalScroll = allowsVerticalScroll
        self.onViewportWidth = onViewportWidth; self.onVerticalOffset = onVerticalOffset
        self.contentTrailingWidth = contentTrailingWidth
        self.onBlankTap = onBlankTap; self.content = content()
    }
    var body: some View {
        GeometryReader { geometry in
        ScrollView(allowsVerticalScroll ? [.horizontal, .vertical] : .horizontal) {
                content
                    .frame(width: max(1, duration * pointsPerSecond + contentTrailingWidth), height: max(contentHeight, geometry.size.height - 26), alignment: .bottomLeading)
                    .background { Color.clear.contentShape(Rectangle()).onTapGesture(perform: onBlankTap) }
                    .padding(.horizontal, geometry.size.width / 2)
            }
            .onAppear {
                onViewportWidth(geometry.size.width)
                let initialY = allowsVerticalScroll ? max(0, contentHeight - max(0, geometry.size.height - 26)) : 0
                verticalOffset = initialY
                position.scrollTo(point: CGPoint(x: max(0, min(duration, time)) * pointsPerSecond, y: initialY))
            }
            .onChange(of: geometry.size.width) { _, width in onViewportWidth(width) }
            .onChange(of: geometry.size.height) { _, height in
                let nextY = allowsVerticalScroll ? max(0, contentHeight - max(0, height - 26)) : 0
                verticalOffset = nextY
                position.scrollTo(point: CGPoint(x: max(0, min(duration, time)) * pointsPerSecond, y: nextY))
            }
            .onChange(of: allowsVerticalScroll) { _, enabled in
                let nextY = enabled ? max(0, contentHeight - max(0, geometry.size.height - 26)) : 0
                verticalOffset = nextY
                position.scrollTo(point: CGPoint(x: max(0, min(duration, time)) * pointsPerSecond, y: nextY))
            }
            .onChange(of: contentHeight) { _, height in
                guard allowsVerticalScroll else { return }
                let nextY = max(0, height - max(0, geometry.size.height - 26))
                verticalOffset = nextY
                position.scrollTo(point: CGPoint(x: max(0, min(duration, time)) * pointsPerSecond, y: nextY))
            }
            .scrollIndicators(.hidden, axes: .horizontal)
            .scrollIndicators(allowsVerticalScroll ? .visible : .hidden, axes: .vertical)
            .scrollBounceBehavior(.basedOnSize)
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
                onVerticalOffset(verticalOffset)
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
            .padding(.top, 26)
            .overlay(alignment: .top) {
                ZStack {
                    Color.black.opacity(0.6)
                    Canvas { context, size in
                        let step = max(1, pointsPerSecond / 4)
                        let phase = (max(0, time) * pointsPerSecond).truncatingRemainder(dividingBy: step)
                        let first = size.width / 2 - phase
                        var ticks = Path()
                        for index in -Int(size.width / step + 2)...Int(size.width / step + 2) {
                            let x = first + Double(index) * step
                            if x >= 0 && x <= size.width {
                            let absoluteTime = time - phase / pointsPerSecond + Double(index) * 0.25
                            guard absoluteTime >= 0, absoluteTime <= duration else { continue }
                            let major = abs(absoluteTime.rounded() - absoluteTime) < 0.03
                                ticks.move(to: CGPoint(x: x, y: major ? 6 : 10))
                                ticks.addLine(to: CGPoint(x: x, y: 16))
                                if major {
                                    let label = Text("\(Int(absoluteTime.rounded()))s")
                                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                                        .foregroundColor(.white.opacity(0.65))
                                    context.draw(context.resolve(label), at: CGPoint(x: x, y: 2), anchor: .top)
                                }
                            }
                        }
                        context.stroke(ticks, with: .color(.white.opacity(0.48)), lineWidth: 1)
                    }.allowsHitTesting(false)
                }
                .frame(height: 20)
                .offset(y: -6)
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
