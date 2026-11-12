import SwiftUI

/// The visible filmstrip cell keeps its gestures separate: the center owns long-press
/// reordering, while large edge targets own source trimming.
struct MainClipCell: View {
    let item: MainTrackItem
    let frames: [UIImage]
    let width: CGFloat
    let timelineOffset: CGFloat
    let timelineUserScrolling: Bool
    let selected: Bool
    let onSelect: () -> Void
    let onPreviewTrim: (Bool, Double) -> Void
    let onCommitTrim: (Bool, Double, CGFloat) -> CGFloat
    let onCancelTrim: () -> Void
    let onMove: (String) -> Bool
    @State private var trimOffset: CGFloat = 0
    @State private var activeEdge: Bool?
    @State private var releaseScrollTarget: CGFloat?
    @State private var releaseEdgeAnchor: CGFloat?
    @State private var startHandleFrame: CGRect = .zero
    @State private var trimStartEdge: CGFloat?
    @GestureState private var trimGestureActive = false
    @State private var dropTarget = false
#if DEBUG
    @State private var debugTouch: CGPoint?
#endif

#if DEBUG
    private func trace(_ event: String) {
        guard ProcessInfo.processInfo.arguments.contains("-VizGestureTrace") else { return }
        let url = ProjectStore.root.appendingPathComponent("clip-drag-trace.txt")
        let data = Data(("\(ProcessInfo.processInfo.systemUptime) \(item.id.uuidString) \(event)\n").utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }; _ = try? handle.seekToEnd(); try? handle.write(contentsOf: data)
        } else { try? data.write(to: url) }
    }
#endif

    private var sourceSpan: Double { max(0.1, item.sourceOut - item.sourceIn) }
    var body: some View {
        let draftLeft = activeEdge == true ? trimOffset : 0
        let draftRight = activeEdge == false ? trimOffset : 0
        let draftWidth = max(0.01, width + draftRight - draftLeft)
        return ZStack(alignment: .leading) {
            HStack(spacing: 0) {
                if frames.isEmpty {
                    Rectangle().fill(VizColors.surfaceElevated)
                        .overlay { Image(systemName: item.kind == .image ? "photo" : "film").foregroundStyle(VizColors.textTertiary) }
                } else {
                    ForEach(frames.indices, id: \.self) { index in
                        Image(uiImage: frames[index]).resizable().scaledToFit()
                            .frame(width: width / CGFloat(frames.count), height: VizTimelineLayout.mainHeight)
                            .background(VizColors.backgroundPrimary).clipped()
                    }
                }
            }
            .frame(width: width, height: VizTimelineLayout.mainHeight)
            .offset(x: -draftLeft)
            .frame(width: draftWidth, height: VizTimelineLayout.mainHeight, alignment: .leading)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: VizCorners.extraSmall))
            .offset(x: draftLeft)
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
            .draggable(item.id.uuidString)
            .dropDestination(for: String.self) { values, _ in
#if DEBUG
                trace("drop values=\(values)")
#endif
                guard let value = values.first else { return false }
                let accepted = onMove(value)
#if DEBUG
                trace("drop accepted=\(accepted)")
#endif
                return accepted
            } isTargeted: {
                dropTarget = $0
#if DEBUG
                trace("targeted=\($0)")
#endif
            }


            if selected {
                if item.kind == .video {
                    trimHandle(isStart: true)
                        .offset(x: activeEdge == true ? boundedTranslation(trimOffset, isStart: true) - 15 : -15)
                }
                trimHandle(isStart: false)
                    .offset(x: width - 29 + (activeEdge == false ? boundedTranslation(trimOffset, isStart: false) : 0))
            }
        }
        .frame(width: width, height: VizTimelineLayout.mainHeight, alignment: .leading)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: VizCorners.extraSmall)
                .stroke(selected ? VizColors.accent : VizColors.border, lineWidth: selected ? 2 : 1)
                .frame(width: draftWidth, height: VizTimelineLayout.mainHeight)
                .offset(x: draftLeft)
                .allowsHitTesting(false)
        }
#if DEBUG
        .overlay {
            GeometryReader { proxy in
                if let touch = debugTouch, ProcessInfo.processInfo.arguments.contains("-VizTrimEvidence") {
                    Circle().fill(.white.opacity(0.55)).overlay(Circle().stroke(.black, lineWidth: 2))
                        .frame(width: 24, height: 24)
                        .position(x: touch.x - proxy.frame(in: .global).minX, y: touch.y - proxy.frame(in: .global).minY)
                }
            }.allowsHitTesting(false)
        }
#endif
        .overlay(alignment: .leading) {
            if dropTarget { Capsule().fill(VizColors.accent).frame(width: 3, height: 64).offset(x: -3) }
        }
        .visualEffect { content, proxy in
            content.offset(x: releaseEdgeAnchor.map { $0 - proxy.frame(in: .global).minX } ?? 0)
        }
        .onChange(of: timelineOffset) { _, offset in
            if let target = releaseScrollTarget, abs(offset - target) < 0.5 {
                releaseScrollTarget = nil; releaseEdgeAnchor = nil
            }
        }
        .onChange(of: timelineUserScrolling) { _, scrolling in
            if scrolling { releaseScrollTarget = nil; releaseEdgeAnchor = nil }
        }
        .onChange(of: trimGestureActive) { wasActive, active in
            if wasActive && !active && activeEdge != nil {
                activeEdge = nil; trimOffset = 0; onCancelTrim()
#if DEBUG
                debugTouch = nil
#endif
            }
        }
        .onDisappear {
            if activeEdge != nil { activeEdge = nil; trimOffset = 0; onCancelTrim() }
        }
        .accessibilityLabel(item.kind == .image ? String(localized: "Photo clip", table: "Viz25") : String(localized: "Video clip", table: "Viz25"))
        .accessibilityIdentifier("timeline.clip.\(item.id.uuidString)")
#if DEBUG
        .overlay {
            GeometryReader { proxy in
                Color.clear.frame(width: 1, height: 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("timeline.debug.clip.\(item.id.uuidString)")
                    .accessibilityValue(String(format: "%.3f,%.3f", proxy.frame(in: .global).minX + draftLeft, draftWidth))
                    .onChange(of: draftLeft) { _, _ in
                        VizTrimDiagnostics.record("clip_layout id=\(item.id) left=\(proxy.frame(in: .global).minX + draftLeft) right=\(proxy.frame(in: .global).minX + draftLeft + draftWidth) width=\(draftWidth)")
                    }
                    .onChange(of: draftRight) { _, _ in
                        VizTrimDiagnostics.record("clip_layout id=\(item.id) left=\(proxy.frame(in: .global).minX + draftLeft) right=\(proxy.frame(in: .global).minX + draftLeft + draftWidth) width=\(draftWidth)")
                    }
                    .onChange(of: proxy.frame(in: .global)) { _, frame in
                        VizTrimDiagnostics.record("clip_frame id=\(item.id) left=\(frame.minX + draftLeft) right=\(frame.minX + draftLeft + draftWidth) width=\(draftWidth) anchor=\(String(describing: releaseEdgeAnchor))")
                    }
            }.allowsHitTesting(false)
        }
#endif
    }

    private func trimHandle(isStart: Bool) -> some View {
        ZStack {
            Rectangle().fill(.clear).frame(width: 44, height: 62)
            RoundedRectangle(cornerRadius: 3)
                .fill(VizColors.accent)
                .frame(width: 11, height: 56)
                .overlay { Capsule().fill(VizColors.accentForeground.opacity(0.75)).frame(width: 2, height: 19) }
        }
        .contentShape(Rectangle())
        .background {
            if isStart {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { startHandleFrame = proxy.frame(in: .global) }
                        .onChange(of: proxy.frame(in: .global)) { _, frame in
                            if activeEdge == nil && releaseScrollTarget == nil { startHandleFrame = frame }
                        }
                }.allowsHitTesting(false)
            }
        }
        .highPriorityGesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($trimGestureActive) { _, active, _ in active = true }
            .onChanged { value in
#if DEBUG
                debugTouch = value.location
                VizTrimDiagnostics.record("clip_touch id=\(item.id) edge=\(isStart ? "start" : "end") x=\(value.location.x) y=\(value.location.y) translation=\(value.translation.width)")
#endif
                if activeEdge == nil {
                    releaseScrollTarget = nil; releaseEdgeAnchor = nil
                    if isStart { trimStartEdge = startHandleFrame.isEmpty ? nil : startHandleFrame.minX + 15 }
                    activeEdge = isStart; onSelect()
                }
                trimOffset = boundedTranslation(value.translation.width, isStart: isStart)
                let source = sourceTime(isStart: isStart, translation: trimOffset)
                onPreviewTrim(isStart, source)
            }
            .onEnded { value in
                let translation = boundedTranslation(value.translation.width, isStart: isStart)
                let source = sourceTime(isStart: isStart, translation: translation)
#if DEBUG
                trace("trim edge=\(isStart ? "start" : "end") fingerStart=\(value.startLocation.x) fingerEnd=\(value.location.x) translation=\(translation) source=\(source) width=\(width)")
                VizTrimDiagnostics.record("clip_release id=\(item.id) edge=\(isStart ? "start" : "end") x=\(value.location.x) translation=\(translation) source=\(source)")
#endif
                activeEdge = nil; trimOffset = 0
                let target = onCommitTrim(isStart, source, translation)
                if isStart, let startEdge = trimStartEdge, abs(timelineOffset - target) >= 0.5 {
                    releaseScrollTarget = target
                    releaseEdgeAnchor = startEdge + timelineOffset - target
                }
                trimStartEdge = nil
#if DEBUG
                VizTrimDiagnostics.record("clip_release_compensation offset=\(timelineOffset) target=\(target) anchor=\(String(describing: releaseEdgeAnchor))")
#endif
#if DEBUG
                debugTouch = nil
                VizTrimDiagnostics.flush()
#endif
                UISelectionFeedbackGenerator().selectionChanged()
            })
        .accessibilityLabel(isStart ? String(localized: "Trim start", table: "Viz25") : String(localized: "Trim end", table: "Viz25"))
        .accessibilityIdentifier("timeline.clip.\(item.id.uuidString).trim.\(isStart ? "start" : "end")")
    }

    private func boundedTranslation(_ translation: CGFloat, isStart: Bool) -> CGFloat {
        let minimum = item.kind == .image ? 0.5 : 0.1
        let span = item.kind == .image ? max(0.1, item.sourceOut) : sourceSpan
        let minWidth = width * CGFloat(min(1, minimum / span))
        let distance = max(0, width - minWidth)
        if isStart {
            let extensionWidth = width * CGFloat(max(0, item.sourceIn) / span)
            return min(distance, max(-extensionWidth, translation))
        }
        let available = item.kind == .image ? max(0, 30 - item.sourceOut) : max(0, (item.sourceDuration ?? item.sourceOut) - item.sourceOut)
        let extensionWidth = width * CGFloat(available / span)
        return max(-distance, min(extensionWidth, translation))
    }

    private func sourceTime(isStart: Bool, translation: CGFloat) -> Double {
        if item.kind == .image {
            return max(0.5, item.sourceOut + Double(translation / max(1, width)) * item.sourceOut)
        }
        let change = Double(translation / max(1, width)) * sourceSpan
        return isStart ? item.sourceIn + change : item.sourceOut + change
    }
}
