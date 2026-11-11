import SwiftUI
import AVKit
import CoreImage
import PhotosUI
import UniformTypeIdentifiers
#if DEBUG
import os
private let vizInteractionLog = OSLog(subsystem: "studio.viz.videoeditor", category: "Interaction")
private func vizTrace(_ message: String) {
    guard ProcessInfo.processInfo.arguments.contains("-VizGestureTrace") else { return }
    let url = ProjectStore.root.appendingPathComponent("gesture-trace.txt")
    let data = Data((message + "\n").utf8)
    if let handle = try? FileHandle(forWritingTo: url) {
        defer { try? handle.close() }; _ = try? handle.seekToEnd(); try? handle.write(contentsOf: data)
    } else { try? data.write(to: url) }
}

@MainActor private final class VizDisplayLinkProbe: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private var intervals: [Double] = []
    func start() {
        guard ProcessInfo.processInfo.arguments.contains("-VizGestureTrace") else { return }
        stop(); intervals.removeAll(); last = nil
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        self.link = link; link.add(to: .main, forMode: .common)
    }
    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        if let last { intervals.append((now - last) * 1000) }
        last = now
    }
    func stop() {
        link?.invalidate(); link = nil; last = nil
        guard !intervals.isEmpty else { return }
        let sorted = intervals.sorted()
        let p50 = sorted[(sorted.count - 1) / 2]
        let p95 = sorted[min(sorted.count - 1, Int(ceil(Double(sorted.count) * 0.95)) - 1)]
        vizTrace("display-link callbacks=\(sorted.count) p50_ms=\(p50) p95_ms=\(p95) max_ms=\(sorted.last ?? 0)")
        intervals.removeAll()
    }
}
#endif

struct PlayerCanvas: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> PlayerView { let view = PlayerView(); view.playerLayer.player = player; return view }
    func updateUIView(_ uiView: PlayerView, context: Context) { uiView.playerLayer.player = player }
}
final class PlayerView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    override init(frame: CGRect) { super.init(frame: frame); playerLayer.videoGravity = .resizeAspect }
    required init?(coder: NSCoder) { fatalError() }
}

private enum Viz43Concept: String, CaseIterable {
    case canvas = "Canvas First", timeline = "Timeline First", focus = "Focus Mode"
}

private enum EditorTool: String, Identifiable {
    case filters, adjust, text, sticker, overlay, sound, speed, rotate
    var id: String { rawValue }
}

private struct TimelineScrollGeometry: Equatable {
    let offset: CGFloat
    let maximum: CGFloat
}

struct EditorView: View {
    @State private var model: EditorModel
    @State private var activeTool: EditorTool?
    @State private var designConcept: Viz43Concept = .canvas
    @State private var filterAll = false
    @State private var exportSize = 1080
    @State private var exportFPS = 30
    @State private var showExport = false
    @State private var showPlaybackControl = true
    @State private var showExportDetails = false
    @State private var selectedStickerID: UUID?
    @State private var selectedTextID: UUID?
    @State private var selectedOverlayID: UUID?
    @State private var selectedAudioID: UUID?
    @State private var layersExpanded = false
    @State private var toolDockHasMore = true
    @State private var showAddMedia = false
    @State private var showAppendPhotos = false
    @State private var showAppendFiles = false
    @State private var appendPhotosItems: [PhotosPickerItem] = []
    @State private var selectedMainItemID: UUID?
    @State private var timelinePosition = ScrollPosition()
    @State private var timelineUserScrolling = false
    @State private var timelineTrimming = false
    @State private var previewTrimLayerID: UUID?
    @State private var resumeAfterLayerTrim = false
    @State private var timelineOffset: CGFloat = 0
    @State private var layerScrollDelta: CGFloat = 0
    @State private var layerDragX: CGFloat?
    @State private var layerScrollTask: Task<Void, Never>?
    @State private var timelineViewport: CGRect = .zero
    @State private var timelineMaxOffset: CGFloat = 0
#if DEBUG
    @State private var displayLinkProbe = VizDisplayLinkProbe()
#endif
    @Environment(\.dismiss) private var dismiss
    init(project: VideoProject) {
        _model = State(initialValue: EditorModel(project: project))
        #if DEBUG
        if let marker = ProcessInfo.processInfo.arguments.firstIndex(of: "-Viz43Concept"), ProcessInfo.processInfo.arguments.indices.contains(marker + 1) {
            let value = ProcessInfo.processInfo.arguments[marker + 1]
            let selected: Viz43Concept = value == "B" ? .timeline : value == "C" ? .focus : .canvas
            _designConcept = State(initialValue: selected)
            if selected == .timeline { _layersExpanded = State(initialValue: true) }
        }
        if let marker = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizUIScreen"),
           ProcessInfo.processInfo.arguments.indices.contains(marker + 1) {
            let screen = ProcessInfo.processInfo.arguments[marker + 1]
            if screen == "layers" { _layersExpanded = State(initialValue: true) }
            if screen == "selectedClip" { _selectedMainItemID = State(initialValue: project.timelineItems.first?.id) }
            if screen == "selectedText" { _selectedTextID = State(initialValue: project.textLayers.first?.id) }
            if screen == "selectedGIF" { _selectedStickerID = State(initialValue: project.stickerLayers.first { $0.filename.lowercased().hasSuffix(".gif") }?.id) }
            if screen == "filters" || screen == "filtersEnd" { _activeTool = State(initialValue: .filters) }
            if screen == "adjust" { _activeTool = State(initialValue: .adjust) }
            if screen == "sticker" || screen == "provider" || screen == "stickersLibrary" { _activeTool = State(initialValue: .sticker) }
            if screen == "overlay" { _activeTool = State(initialValue: .overlay) }
            if ["text", "fonts", "textAnimation", "textStyle", "textTiming"].contains(screen) { _activeTool = State(initialValue: .text) }
            if screen == "music" || screen == "sound" { _activeTool = State(initialValue: .sound) }
            if screen == "speed" { _activeTool = State(initialValue: .speed) }
            if screen == "rotate" || screen == "crop" { _activeTool = State(initialValue: .rotate) }
            if screen == "export" { _showExport = State(initialValue: true) }
        }
        #endif
    }

    var body: some View {
        ZStack {
            VizDesign.canvas.ignoresSafeArea()
            VStack(spacing: 0) {
                ZStack {
                    HStack(spacing: VizSpacing.s4) {
                        Button { model.undo() } label: { VizIcon(.undo, size: 20).frame(width: 44, height: 44) }
                            .disabled(!model.canUndo).foregroundStyle(model.canUndo ? VizColors.textPrimary : VizColors.disabled).accessibilityLabel("Undo")
                        Button { model.redo() } label: { VizIcon(.redo, size: 20).frame(width: 44, height: 44) }
                            .disabled(!model.canRedo).foregroundStyle(model.canRedo ? VizColors.textPrimary : VizColors.disabled).accessibilityLabel("Redo")
                    }
                    HStack {
                        Button { dismiss() } label: { VizIcon(.back, size: 20).frame(width: 44, height: 44) }.accessibilityLabel("Back to projects")
                        #if DEBUG
                        Menu {
                            ForEach(Viz43Concept.allCases, id: \.self) { concept in
                                Button(concept.rawValue) {
                                    designConcept = concept
                                    layersExpanded = concept == .timeline && layerCount > 0
                                }
                            }
                        } label: {
                            Image(systemName: "rectangle.3.group").font(.system(size: 17)).frame(width: 44, height: 44)
                        }.accessibilityLabel("Editor concept").accessibilityIdentifier("editor.concept")
                        #endif
                        Spacer()
                        Button { showExport = true } label: {
                            VizIcon(.export, size: 20).frame(width: 44, height: 44)
                        }.accessibilityLabel("Export")
                    }
                }.padding(.horizontal, VizSpacing.s16).padding(.vertical, VizSpacing.s4)
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        let videoWidth = min(proxy.size.width, proxy.size.height * model.displayAspectRatio)
                        let videoHeight = videoWidth / model.displayAspectRatio
                        PlayerCanvas(player: model.player)
                            .frame(width: videoWidth, height: videoHeight)
                            .background(.black)
                            .clipShape(RoundedRectangle(cornerRadius: VizCorners.extraSmall))
                            .onTapGesture { showPlaybackControl = true; schedulePlaybackControlHide() }
                        if model.project.mainTrack != nil && !model.previewReady,
                           let image = model.mainItem(at: model.playhead).flatMap({ model.clipFrames[$0.id] }) ?? model.thumbnail {
                            Image(uiImage: image).resizable().scaledToFit()
                                .frame(width: videoWidth, height: videoHeight)
                                .allowsHitTesting(false)
                        }
                        ZStack {
                            LinearGradient(colors: [.clear, .black.opacity(0.68)], startPoint: .top, endPoint: .bottom)
                                .allowsHitTesting(false)
                            HStack {
                                Text(timecode(model.project.mainTrack == nil ? max(0, (model.playhead - model.project.trimStart) / max(0.1, model.project.speed)) : model.playhead))
                                Spacer(minLength: 44)
                                Text(timecode(model.project.playbackDuration))
                            }
                            .font(VizTypography.timecode).monospacedDigit()
                            .foregroundStyle(.white).shadow(color: .black.opacity(0.8), radius: 3)
                            .padding(.horizontal, VizSpacing.s12)
                            Button {
                                model.togglePlay()
                                showPlaybackControl = true
                                schedulePlaybackControlHide()
                            } label: {
                                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(.white).shadow(color: .black.opacity(0.8), radius: 3)
                                    .frame(width: 44, height: 44)
                                    .opacity(model.isPlaying && !showPlaybackControl ? 0.45 : 1)
                            }.accessibilityLabel(model.isPlaying ? "Pause" : "Play").accessibilityIdentifier("editor.playback")
                        }
                        .frame(width: videoWidth, height: 44)
                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: VizCorners.extraSmall, bottomTrailingRadius: VizCorners.extraSmall))
                        .position(x: proxy.size.width / 2, y: proxy.size.height - 22)
                        ForEach(model.project.stickerLayers) { layer in
                            if (model.playhead >= layer.start && model.playhead < layer.end) || previewTrimLayerID == layer.id {
                                StickerSelectionHandle(layer: layer, videoSize: CGSize(width: videoWidth, height: videoHeight),
                                                       selected: selectedStickerID == layer.id) { edit in
                                    model.change { project in
                                        guard let index = project.stickerLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                                        edit(&project.stickerLayers[index])
                                    }
                                } onSelect: { if selectedStickerID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedStickerID = layer.id } }
                                .position(x: (proxy.size.width - videoWidth) / 2 + videoWidth * layer.centerX,
                                          y: proxy.size.height - videoHeight + videoHeight * layer.centerY)
                            }
                        }
                        ForEach(model.project.imageOverlays) { layer in
                            if (model.playhead >= layer.start && model.playhead < layer.end) || previewTrimLayerID == layer.id {
                                OverlaySelectionHandle(layer: layer, videoSize: CGSize(width: videoWidth, height: videoHeight),
                                                       selected: selectedOverlayID == layer.id) { edit in
                                    model.change { project in
                                        guard let index = project.imageOverlays.firstIndex(where: { $0.id == layer.id }) else { return }
                                        edit(&project.imageOverlays[index])
                                    }
                                } onSelect: { if selectedOverlayID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedOverlayID = layer.id } }
                                .position(x: (proxy.size.width - videoWidth) / 2 + videoWidth * layer.centerX,
                                          y: proxy.size.height - videoHeight + videoHeight * layer.centerY)
                            }
                        }
                        ForEach(model.project.textLayers) { layer in
                            if (model.playhead >= layer.start && model.playhead < layer.end) || previewTrimLayerID == layer.id {
                                TextSelectionHandle(layer: layer, videoSize: CGSize(width: videoWidth, height: videoHeight),
                                                    selected: selectedTextID == layer.id) { edit in
                                    model.change { project in
                                        guard let index = project.textLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                                        edit(&project.textLayers[index])
                                    }
                                } onSelect: { if selectedTextID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedTextID = layer.id } }
                                .position(x: (proxy.size.width - videoWidth) / 2 + videoWidth * layer.centerX,
                                          y: proxy.size.height - videoHeight + videoHeight * layer.centerY)
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
                .padding(.bottom, designConcept == .focus ? 12 : 5)
                timeline
                    .padding(.horizontal, designConcept == .focus ? VizSpacing.s12 : 0)
                    .padding(.bottom, designConcept == .focus ? VizSpacing.s4 : 0)
            }
        }
        .foregroundStyle(VizColors.textPrimary)
        .preferredColorScheme(.dark)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tools.opacity(model.isPlaying ? 0 : 1).allowsHitTesting(!model.isPlaying)
        }
        .onChange(of: model.isPlaying) { _, playing in
            if playing { schedulePlaybackControlHide() }
            else { showPlaybackControl = true }
        }
        #if DEBUG
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "-VizUISeek"), arguments.indices.contains(index + 1),
               let time = Double(arguments[index + 1]) { model.seek(to: time) }
            if ProcessInfo.processInfo.arguments.contains("selectedGIF") { model.seek(to: 0.3) }
            if ProcessInfo.processInfo.arguments.contains("selectedText"), let text = model.project.textLayers.first {
                model.seek(to: min(text.end - 0.05, text.start + 0.2))
            }
        }
        #endif
#if DEBUG
        .overlay(alignment: .topLeading) {
            VStack {
                Text("Timeline offset").accessibilityIdentifier("timeline.debug.offset")
                    .accessibilityValue(String(format: "%.3f", timelineOffset))
                Text("Timeline metrics").accessibilityIdentifier("timeline.debug.metrics")
                    .accessibilityValue("\(model.debugSeekRequests),\(model.debugSeekSubmissions),\(model.debugSeekCompletions),\(model.debugRebuilds),\(model.debugThumbnailPasses),\(model.debugThumbnailFrames),\(Int(model.debugThumbnailMilliseconds.rounded()))")
                Text("Timeline seek detail").accessibilityIdentifier("timeline.debug.seekdetail")
                    .accessibilityValue(Text(verbatim: "\(model.debugScrollUpdates)|\(model.debugDistinctSeekTicks)|\(model.debugDistinctThirtyHzBins)|\(model.debugOverwrittenPendingSeeks)"))
                Text("Stale seek completions").accessibilityIdentifier("timeline.debug.staleseeks")
                    .accessibilityValue(Text(verbatim: "\(model.debugStaleSeekCompletions)"))
            }.font(.system(size: 1)).foregroundStyle(.white.opacity(0.1)).allowsHitTesting(false)
        }
#endif
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showExport) { exportSheet }
        .photosPicker(isPresented: $showAppendPhotos, selection: $appendPhotosItems, maxSelectionCount: 20,
                      matching: .any(of: [.videos, .images]), preferredItemEncoding: .current)
        .confirmationDialog(String(localized: "Add to timeline", table: "Viz24"), isPresented: $showAddMedia) {
            Button(String(localized: "Gallery", table: "Viz24")) { showAppendPhotos = true }
            Button(String(localized: "Files", table: "Viz24")) { showAppendFiles = true }
        }
        .fileImporter(isPresented: $showAppendFiles, allowedContentTypes: [.movie, .video, .image], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                Task {
                    let scoped = urls.filter { $0.startAccessingSecurityScopedResource() }
                    await model.appendMedia(urls)
                    for url in scoped { url.stopAccessingSecurityScopedResource() }
                }
            case .failure(let error): model.errorMessage = error.localizedDescription
            }
        }
        .onChange(of: appendPhotosItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var urls: [URL] = []
                do {
                    for item in items {
                        if let movie = try await item.loadTransferable(type: ImportedMovie.self) { urls.append(movie.url) }
                        else if let data = try await item.loadTransferable(type: Data.self) {
                            let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
                            try data.write(to: url, options: .atomic); urls.append(url)
                        }
                    }
                    await model.appendMedia(urls)
                } catch { model.errorMessage = error.localizedDescription }
                for url in urls { try? FileManager.default.removeItem(at: url) }
                appendPhotosItems = []
            }
        }
        .sheet(item: $activeTool, onDismiss: { model.finishSheetDraft(apply: false) }) { tool in
            if tool == .sticker { StickerProviderBrowser(model: model).presentationDetents([.large]) }
            else if tool == .overlay { OverlayBrowser(model: model).presentationDetents([.medium, .large]) }
            else if tool == .text { TextBrowser(model: model, selectedID: selectedTextID).presentationDetents([.height(320), .large]) }
            else if tool == .sound { AudioBrowser(model: model, clipID: selectedMainItemID ?? model.mainItem(at: model.playhead)?.id, selectedLayerID: selectedAudioID).presentationDetents([.medium, .large]) }
            else if tool == .rotate, let item = activeMainItem {
                let start = model.project.timelineItems.prefix { $0.id != item.id }.reduce(0.0) { $0 + $1.timelineDuration }
                let sourceTime = model.project.mainTrack == nil ? model.playhead : item.sourceIn + min(max(0, model.playhead - start), max(0, item.timelineDuration - 0.05)) * item.speed
                let previewTime = model.project.mainTrack == nil ? sourceTime : start + max(0, (sourceTime - item.sourceIn) / max(0.1, item.speed))
                CropEditor(item: item, project: model.project, canvasAspect: model.sourceAspectRatio,
                           sourceURL: ProjectStore.mediaURL(for: model.project, item: item), sourceTime: sourceTime, projectTime: previewTime,
                           cancel: { model.finishSheetDraft(apply: false); activeTool = nil },
                           apply: { crop, angle in
                               if item.crop == nil && crop == ClipCrop() && abs((angle - item.rotationDegrees).truncatingRemainder(dividingBy: 360)) < 0.0001 {
                                   model.finishSheetDraft(apply: false); activeTool = nil; return
                               }
                               model.change { project in
                                   if project.mainTrack == nil {
                                       project.crop = crop; project.rotationQuarterTurns = 0; project.rotationDegrees = angle
                                   } else if let index = project.mainTrack?.firstIndex(where: { $0.id == item.id }) {
                                       project.mainTrack?[index].crop = crop
                                       project.mainTrack?[index].rotationDegrees = angle
                                   }
                               }
                               model.finishSheetDraft(apply: true); activeTool = nil
                           })
                    .onAppear { if model.isPlaying { model.togglePlay() }; model.beginSheetDraft() }
                    .presentationDetents([.large])
            }
            else {
                NavigationStack {
                    Group {
                        if tool == .filters { filterControls }
                        else if tool == .adjust { adjustmentControls }
                        else if tool == .speed { speedControls }
                        else { rotateControls }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, VizSpacing.s16)
                    .background(VizColors.surfaceElevated)
                    .navigationTitle(tool == .speed ? String(localized: "Speed", table: "Viz21") :
                                     tool == .rotate ? String(localized: "Rotate", table: "Viz21") : tool.rawValue.capitalized)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        EditingSheetActions(
                            cancel: { model.finishSheetDraft(apply: false); activeTool = nil },
                            apply: {
                                if tool == .filters && filterAll { applyFilterToAll() }
                                model.finishSheetDraft(apply: true); activeTool = nil
                            })
                    }
                    .onAppear { filterAll = false; model.beginSheetDraft() }
                }
                .foregroundStyle(VizColors.textPrimary)
                .preferredColorScheme(.dark)
                .tint(VizColors.accent)
                .presentationDetents([.height(tool == .adjust ? 360 : 280), .large])
            }
        }
        .alert("Viz", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("-VizUIPlay") {
                try? await Task.sleep(for: .seconds(7))
                model.seek(to: 0.6)
                try? await Task.sleep(for: .seconds(1))
                model.togglePlay()
                try? await Task.sleep(for: .seconds(1))
                let videoBoundaryTime = model.player.currentTime().seconds
                model.player.pause(); model.isPlaying = false
                model.seek(to: 1.5)
                try? await Task.sleep(for: .milliseconds(300))
                model.togglePlay()
                try? await Task.sleep(for: .milliseconds(650))
                let status = model.player.currentItem?.status.rawValue ?? -99
                let time = model.player.currentTime().seconds
                let report = "status=\(status) videoBoundaryTime=\(videoBoundaryTime) imageBoundaryTime=\(time) playing=\(model.isPlaying) error=\(model.player.currentItem?.error?.localizedDescription ?? "none")"
                try? report.write(to: ProjectStore.root.appendingPathComponent("multiclip-ui-play.txt"), atomically: true, encoding: .utf8)
            }
            if let marker = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizUISeek"),
               ProcessInfo.processInfo.arguments.indices.contains(marker + 1),
               let second = Double(ProcessInfo.processInfo.arguments[marker + 1]) {
                try? await Task.sleep(for: .seconds(2))
                model.seek(to: second)
            }
        }
        #endif
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 0) {
                if layerCount > 0 {
                    Button {
                        withAnimation(.easeInOut(duration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.18)) { layersExpanded.toggle() }
                    } label: {
                        HStack(spacing: VizSpacing.s4) {
                            VizIcon(.layers, size: 15)
                            Text("\(layerCount)").font(VizTypography.caption)
                            Image(systemName: layersExpanded ? "chevron.down" : "chevron.up").font(.caption2)
                        }
                        .foregroundStyle(VizColors.textSecondary)
                        .padding(.horizontal, VizSpacing.s8).frame(height: 28)
                        .background(VizColors.surfaceElevated, in: Capsule())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(layersExpanded ? String(localized: "Hide layers", table: "Viz22") : String(localized: "Show layers", table: "Viz22"))
                    .accessibilityIdentifier("timeline.layers.toggle")
                    .padding(.leading, VizSpacing.s4)
                }
            multiClipTimeline
                .padding(.horizontal, VizSpacing.s12).padding(.vertical, VizSpacing.s4)
        }
        .background(VizColors.backgroundSecondary, in: RoundedRectangle(cornerRadius: designConcept == .focus ? VizCorners.medium : VizCorners.card))
    }

    private var multiClipTimeline: some View {
        let items = model.project.timelineItems
        let pixelsPerSecond = VizTimelineLayout.pointsPerSecond
        let widths: [CGFloat] = items.map { CGFloat($0.timelineDuration) * pixelsPerSecond }
        let trackWidth = widths.reduce(0, +)
        let layerHeight: CGFloat = layersExpanded && layerCount > 0 ? min(designConcept == .timeline ? 260 : VizTimelineLayout.maxLayerHeight, CGFloat(layerCount) * VizTimelineLayout.layerHeight + CGFloat(max(0, layerCount - 1)) * VizTimelineLayout.rowGap) : 0
        let projectTime = model.project.mainTrack == nil ? max(0, (model.playhead - model.project.trimStart) / max(0.1, model.project.speed)) : model.playhead
        return VStack(spacing: VizSpacing.s4) {
            GeometryReader { geometry in
              ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                  Color.clear.frame(width: geometry.size.width / 2, height: VizTimelineLayout.mainHeight + layerHeight)
                      .contentShape(Rectangle()).onTapGesture { clearTimelineSelection() }
                  VStack(alignment: .leading, spacing: VizTimelineLayout.rowGap) {
                  if layersExpanded && layerCount > 0 {
                      expandedLayers.frame(width: trackWidth, height: layerHeight)
                  }
                  HStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        MainClipCell(item: item,
                                     frames: model.project.mainTrack == nil ? model.timelineFrames : model.clipStripFrames[item.id] ?? [],
                                     width: widths[index], timelineOffset: timelineOffset,
                                     timelineUserScrolling: timelineUserScrolling, selected: selectedMainItemID == item.id,
                                     onSelect: { if selectedMainItemID != item.id { clearTimelineSelection(); selectedMainItemID = item.id } },
                                     onPreviewTrim: { isStart, sourceTime in
                                         timelineTrimming = true
                                         let start = items.prefix(index).reduce(0) { $0 + $1.timelineDuration }
                                         let local = max(0, min(item.timelineDuration, (sourceTime - item.sourceIn) / max(0.1, item.speed)))
                                         let target = start + local
                                         model.seek(to: model.project.mainTrack == nil ? model.project.trimStart + target * model.project.speed : target)
                                     },
                                     onCommitTrim: { isStart, sourceTime, translation in
                                         let requestedOffset = max(0, timelineOffset - (isStart ? translation : 0))
                                         if item.kind == .image { model.changeImageDuration(id: item.id, seconds: sourceTime) }
                                         else { model.trimMainVideo(id: item.id, isStart: isStart, sourceTime: sourceTime) }
                                         let offset = min(CGFloat(model.project.playbackDuration) * pixelsPerSecond, requestedOffset)
                                         let projectTime = Double(offset / pixelsPerSecond)
                                         timelinePosition.scrollTo(x: offset)
                                         model.seek(to: model.project.mainTrack == nil ? model.project.trimStart + projectTime * model.project.speed : projectTime)
                                         timelineTrimming = false
                                         return offset
                                     },
                                     onCancelTrim: { timelineTrimming = false },
                                     onMove: { identifier in
                                         guard let source = items.firstIndex(where: { $0.id.uuidString == identifier }) else { return false }
                                         model.moveMainItem(from: source, to: index)
                                         UISelectionFeedbackGenerator().selectionChanged()
                                         return true
                                     })
                    }
                    Button { showAddMedia = true } label: {
                        Image(systemName: "plus").font(.system(size: 22, weight: .medium))
                            .frame(width: 54, height: 54)
                            .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.small))
                    }
                        .accessibilityLabel(String(localized: "Add video or photo", table: "Viz24"))
                  }
                  }
                  // Account for the add-media button so the content's end corresponds
                  // to the last project frame under the fixed playhead.
                  Color.clear.frame(width: max(0, geometry.size.width / 2 - 54), height: VizTimelineLayout.mainHeight + layerHeight)
                      .contentShape(Rectangle()).onTapGesture { clearTimelineSelection() }
                }
              }
              .scrollPosition($timelinePosition)
              .onScrollPhaseChange { _, phase in
                  let scrolling = phase == .interacting || phase == .decelerating
                  if scrolling != timelineUserScrolling { model.resetTimelineSeekDeduplication() }
                  timelineUserScrolling = scrolling
                  model.timelineScrubbing = timelineUserScrolling
              }
              .onScrollGeometryChange(for: TimelineScrollGeometry.self) { geometry in
                  TimelineScrollGeometry(offset: geometry.contentOffset.x,
                                         maximum: max(0, geometry.contentSize.width - geometry.containerSize.width + geometry.contentInsets.trailing))
              } action: { _, geometry in
#if DEBUG
                  model.noteScrollGeometryUpdate()
                  VizTrimDiagnostics.record("scroll offset=\(geometry.offset) maximum=\(geometry.maximum)")
#endif
                  let offset = geometry.offset
                  if layerDragX != nil { layerScrollDelta += offset - timelineOffset }
                  timelineOffset = offset
                  timelineMaxOffset = geometry.maximum
                  guard timelineUserScrolling, layerDragX == nil else { return }
                  let time = max(0, min(model.project.playbackDuration, Double(offset / pixelsPerSecond)))
                  let desired = model.project.mainTrack == nil ? model.project.trimStart + time * model.project.speed : time
                  model.seekFromTimeline(to: desired)
              }
              .onChange(of: projectTime) { _, time in
                  if !timelineUserScrolling && !timelineTrimming && layerDragX == nil { timelinePosition.scrollTo(x: CGFloat(time) * pixelsPerSecond) }
              }
              .onAppear {
                  timelineViewport = geometry.frame(in: .global)
                  timelinePosition.scrollTo(x: CGFloat(projectTime) * pixelsPerSecond)
              }
              .onChange(of: geometry.frame(in: .global)) { _, frame in timelineViewport = frame }
              .onDisappear { model.timelineScrubbing = false; stopLayerScroll() }
              .overlay {
                  Rectangle().fill(.white).frame(width: 2).allowsHitTesting(false)
              }
              .accessibilityIdentifier("timeline.scroll")
              .accessibilityLabel(String(localized: "Scrub project timeline", table: "Viz24"))
              .accessibilityValue(timecode(projectTime))
              .accessibilityAdjustableAction { direction in
                  let delta: Double = direction == .increment ? 1 : -1
                  let time = max(0, min(model.project.playbackDuration, projectTime + delta))
                  model.seek(to: model.project.mainTrack == nil ? model.project.trimStart + time * model.project.speed : time)
              }
            }
            .frame(height: VizTimelineLayout.mainHeight + (layerHeight > 0 ? layerHeight + VizTimelineLayout.rowGap : 0))
        }
    }

    private func updateLayerScroll(_ x: CGFloat?) {
#if DEBUG
        if layerDragX == nil || x == nil { vizTrace("scroll finger=\(String(describing: x)) viewport=\(timelineViewport) offset=\(timelineOffset) max=\(timelineMaxOffset) delta=\(layerScrollDelta)") }
#endif
        guard let x else { stopLayerScroll(); return }
        if layerDragX == nil {
            layerScrollDelta = 0
#if DEBUG
            displayLinkProbe.start()
#endif
        }
        layerDragX = x
        guard layerScrollTask == nil else { return }
        layerScrollTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, let finger = layerDragX else { break }
                let edge: CGFloat = 48
                let left = max(0, min(1, (timelineViewport.minX + edge - finger) / edge))
                let right = max(0, min(1, (finger - timelineViewport.maxX + edge) / edge))
                let step = (right - left) * 6
                // The add-media button makes the content wider than the project's
                // time range. It must not pull the playhead past the last frame.
                let timeEnd = CGFloat(model.project.playbackDuration) * VizTimelineLayout.pointsPerSecond
                let next = min(timelineMaxOffset, timeEnd, max(0, timelineOffset + step))
                if next != timelineOffset {
                    timelinePosition.scrollTo(x: next)
                }
            }
        }
    }

    private func stopLayerScroll() {
        let didDrag = layerDragX != nil
        layerScrollTask?.cancel(); layerScrollTask = nil; layerDragX = nil; layerScrollDelta = 0
#if DEBUG
        displayLinkProbe.stop()
#endif
        if didDrag && !timelineTrimming {
            let time = min(model.project.playbackDuration, max(0, Double(timelineOffset / VizTimelineLayout.pointsPerSecond)))
            model.seek(to: model.project.mainTrack == nil ? model.project.trimStart + time * model.project.speed : time)
        }
    }

    private func canSplit(_ item: MainTrackItem) -> Bool {
        guard item.kind == .video, !model.isExporting, !model.isPlaying, !timelineTrimming, !timelineUserScrolling,
              let index = model.project.timelineItems.firstIndex(where: { $0.id == item.id }) else { return false }
        let start = model.project.timelineItems.prefix(index).reduce(0) { $0 + $1.timelineDuration }
        let time = model.project.mainTrack == nil ? (model.playhead - model.project.trimStart) / max(0.1, model.project.speed) : model.playhead
        let local = time - start
        let sourceLocal = local * max(0.1, item.speed)
        return local >= 0.12 && item.timelineDuration - local >= 0.12 && sourceLocal >= 0.1 && item.sourceOut - item.sourceIn - sourceLocal >= 0.1
    }

    private func clearTimelineSelection() {
        selectedMainItemID = nil; selectedTextID = nil; selectedStickerID = nil
        selectedOverlayID = nil; selectedAudioID = nil
    }

    private func schedulePlaybackControlHide() {
        guard model.isPlaying else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if model.isPlaying { showPlaybackControl = false }
        }
    }

    private var layerCount: Int {
        model.project.stickerLayers.count + model.project.textLayers.count + model.project.imageOverlays.count + model.project.audioLayers.count
    }
    private var visibleLayerIDs: Set<UUID> {
        let rows: [(id: UUID, start: Double, end: Double)] =
            model.project.textLayers.map { ($0.id, $0.start, $0.end) } +
            model.project.stickerLayers.map { ($0.id, $0.start, $0.end) } +
            model.project.imageOverlays.map { ($0.id, $0.start, $0.end) } +
            model.project.audioLayers.map { ($0.id, $0.start, $0.start + $0.duration) }
        return layersExpanded ? Set(rows.map(\.id)) : []
    }
    private var activeMainItem: MainTrackItem? {
        model.project.timelineItems.first(where: { $0.id == selectedMainItemID }) ?? model.mainItem(at: model.playhead)
    }

    private var activeGrade: VideoProject {
        var grade = model.project
        if model.project.mainTrack != nil, let item = activeMainItem {
            grade.filter = item.filterOverride ?? grade.filter
            grade.intensity = item.intensityOverride ?? grade.intensity
            grade.adjustments = item.adjustmentsOverride ?? grade.adjustments
        }
        return grade
    }

    private func editGrade(_ edit: (inout VideoProject) -> Void) {
        let selectedID = activeMainItem?.id
        model.change { project in
            guard let selectedID, let index = project.mainTrack?.firstIndex(where: { $0.id == selectedID }) else {
                edit(&project); return
            }
            var grade = project
            let item = project.mainTrack![index]
            grade.filter = item.filterOverride ?? project.filter
            grade.intensity = item.intensityOverride ?? project.intensity
            grade.adjustments = item.adjustmentsOverride ?? project.adjustments
            edit(&grade)
            project.mainTrack?[index].filterOverride = grade.filter
            project.mainTrack?[index].intensityOverride = grade.intensity
            project.mainTrack?[index].adjustmentsOverride = grade.adjustments
        }
    }

    private func applyFilterToAll() {
        let filter = activeGrade.filter
        let intensity = activeGrade.intensity
        model.applyFilterToAll(filter, intensity: intensity)
    }

    private var expandedLayers: some View {
        ScrollView {
            LazyVStack(spacing: VizTimelineLayout.rowGap) {
                ForEach(model.project.textLayers.filter { visibleLayerIDs.contains($0.id) }) { layer in
                    layerRow(id: layer.id, icon: .text, label: layer.text, start: layer.start, end: layer.end,
                             selected: selectedTextID == layer.id, tool: .text) { value in
                        model.updateInteractiveEdit { project in
                            guard let index = project.textLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            let length = project.textLayers[index].end - project.textLayers[index].start
                            project.textLayers[index].start = value
                            project.textLayers[index].end = value + length
                        }
                    } onSelect: { if selectedTextID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedTextID = layer.id } } onResize: { newStart, newEnd in
                        model.updateInteractiveEdit { project in
                            guard let index = project.textLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.textLayers[index].start = newStart; project.textLayers[index].end = newEnd
                        }
                    } onReset: {
                        model.change { project in
                            guard let index = project.textLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.textLayers[index].centerX = 0.5; project.textLayers[index].centerY = 0.5
                            project.textLayers[index].scale = 1; project.textLayers[index].rotation = 0
                        }
                    } onDuplicate: {
                        model.change { project in
                            guard let item = project.textLayers.first(where: { $0.id == layer.id }) else { return }
                            var copy = item; copy.id = UUID(); project.textLayers.append(copy)
                        }
                    } onDelete: { model.change { $0.textLayers.removeAll { $0.id == layer.id } } }
                }
                ForEach(model.project.stickerLayers.filter { visibleLayerIDs.contains($0.id) }) { layer in
                    layerRow(id: layer.id, icon: .sticker, label: layer.name, start: layer.start, end: layer.end,
                             selected: selectedStickerID == layer.id, tool: .sticker) { value in
                        model.updateInteractiveEdit { project in
                            guard let index = project.stickerLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            let length = project.stickerLayers[index].end - project.stickerLayers[index].start
                            project.stickerLayers[index].start = value
                            project.stickerLayers[index].end = value + length
                        }
                    } onSelect: { if selectedStickerID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedStickerID = layer.id } } onResize: { newStart, newEnd in
                        model.updateInteractiveEdit { project in
                            guard let index = project.stickerLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.stickerLayers[index].start = newStart; project.stickerLayers[index].end = newEnd
                        }
                    } onReset: {
                        model.change { project in
                            guard let index = project.stickerLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.stickerLayers[index].centerX = 0.5; project.stickerLayers[index].centerY = 0.5
                            project.stickerLayers[index].width = 0.32; project.stickerLayers[index].rotation = 0
                        }
                    } onDuplicate: {
                        model.change { project in
                            guard let item = project.stickerLayers.first(where: { $0.id == layer.id }) else { return }
                            var copy = item; copy.id = UUID(); project.stickerLayers.append(copy)
                        }
                    } onDelete: { model.change { $0.stickerLayers.removeAll { $0.id == layer.id } } }
                }
                ForEach(model.project.imageOverlays.filter { visibleLayerIDs.contains($0.id) }) { layer in
                    layerRow(id: layer.id, icon: .overlay, label: "Photo", start: layer.start, end: layer.end,
                             selected: selectedOverlayID == layer.id, tool: .overlay) { value in
                        model.updateInteractiveEdit { project in
                            guard let index = project.imageOverlays.firstIndex(where: { $0.id == layer.id }) else { return }
                            let length = project.imageOverlays[index].end - project.imageOverlays[index].start
                            project.imageOverlays[index].start = value
                            project.imageOverlays[index].end = value + length
                        }
                    } onSelect: { if selectedOverlayID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedOverlayID = layer.id } } onResize: { newStart, newEnd in
                        model.updateInteractiveEdit { project in
                            guard let index = project.imageOverlays.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.imageOverlays[index].start = newStart; project.imageOverlays[index].end = newEnd
                        }
                    } onReset: {
                        model.change { project in
                            guard let index = project.imageOverlays.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.imageOverlays[index].centerX = 0.5; project.imageOverlays[index].centerY = 0.5
                            project.imageOverlays[index].width = 0.5; project.imageOverlays[index].rotation = 0
                        }
                    } onDuplicate: {
                        model.change { project in
                            guard let item = project.imageOverlays.first(where: { $0.id == layer.id }) else { return }
                            var copy = item; copy.id = UUID(); project.imageOverlays.append(copy)
                        }
                    } onDelete: { model.change { $0.imageOverlays.removeAll { $0.id == layer.id } } }
                }
                ForEach(model.project.audioLayers.filter { visibleLayerIDs.contains($0.id) }) { layer in
                    layerRow(id: layer.id, icon: .sound, label: layer.name, start: layer.start, end: layer.start + layer.duration,
                             selected: selectedAudioID == layer.id, tool: .sound, tint: layer.kind == .music ? VizColors.trackMusic : layer.kind == .voice ? VizColors.trackVoice : VizColors.trackSound) { value in
                        model.updateInteractiveEdit { project in
                            guard let index = project.audioLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.audioLayers[index].start = value
                        }
                    } onSelect: { if selectedAudioID != layer.id || selectedMainItemID != nil { clearTimelineSelection(); selectedAudioID = layer.id } } onResize: { newStart, newEnd in
                        model.updateInteractiveEdit { project in
                            guard let index = project.audioLayers.firstIndex(where: { $0.id == layer.id }) else { return }
                            project.audioLayers[index].start = newStart; project.audioLayers[index].duration = newEnd - newStart
                        }
                    } onDuplicate: {
                        model.change { project in
                            guard let item = project.audioLayers.first(where: { $0.id == layer.id }) else { return }
                            var copy = item; copy.id = UUID(); project.audioLayers.append(copy)
                        }
                    } onDelete: { model.change { $0.audioLayers.removeAll { $0.id == layer.id } } }
                }
            }
        }.frame(maxHeight: designConcept == .timeline ? 260 : VizTimelineLayout.maxLayerHeight)
            .accessibilityIdentifier("timeline.layers.scroll")
    }

    private func layerRow(id: UUID, icon: VizIcon.Symbol, label: String, start: Double, end: Double,
                          selected: Bool, tool: EditorTool, tint: Color? = nil, onMove: @escaping (Double) -> Void,
                          onSelect: @escaping () -> Void, onResize: @escaping (Double, Double) -> Void, onReset: (() -> Void)? = nil,
                          onDuplicate: @escaping () -> Void, onDelete: @escaping () -> Void) -> some View {
        LayerTimelineRow(id: id, icon: icon, label: label, start: start, end: end,
                         autoScrollDelta: layerScrollDelta, onDragPosition: updateLayerScroll,
                         range: model.project.mainTrack == nil ? model.project.trimStart...model.project.trimEnd : 0...model.project.playbackDuration,
                         snapPoints: layerSnapPoints,
                         tint: tint ?? (icon == .text ? VizColors.trackText : icon == .sticker ? VizColors.trackSticker : VizColors.trackImage),
                         selected: selected,
                         onMove: onMove, onSelect: onSelect, onResize: onResize,
                         onBeginEdit: { model.beginInteractiveEdit() }, onEndEdit: { model.endInteractiveEdit() },
                         onTrimActivity: { active, newStart, newEnd in
                             if active {
                                 resumeAfterLayerTrim = model.isPlaying
                                 if resumeAfterLayerTrim { model.togglePlay() }
                             }
                             timelineTrimming = active
                             previewTrimLayerID = active ? id : nil
                             if active, let newStart, let newEnd, !model.isPlaying,
                                model.playhead < newStart || model.playhead >= newEnd {
                                 model.seek(to: (newStart + newEnd) / 2)
                             }
                             if !active {
                                 let timelineTime = min(model.project.playbackDuration, max(0, Double(timelineOffset / VizTimelineLayout.pointsPerSecond)))
                                 let target = model.project.mainTrack == nil
                                     ? model.project.trimStart + timelineTime * model.project.speed : timelineTime
                                 if abs(model.playhead - target) > 1.0 / 600 { model.seek(to: target) }
                                 if resumeAfterLayerTrim {
                                     resumeAfterLayerTrim = false
                                     if !model.isPlaying { model.togglePlay() }
                                 }
                             }
                         },
                         onTrimProgress: { draftStart, draftEnd in
                             guard !model.isPlaying else { return }
                             let lower = max(start, draftStart)
                             let upper = min(end, draftEnd)
                             guard upper > lower else { return }
                             if model.playhead < lower || model.playhead >= upper {
                                 model.seek(to: min(max(model.playhead, lower + min(0.025, (upper - lower) / 2)), upper - min(0.025, (upper - lower) / 2)))
                             }
                         },
                         onEdit: { activeTool = tool },
                         onReset: onReset, onDuplicate: onDuplicate, onDelete: onDelete)
    }

    private var layerSnapPoints: [Double] {
        if model.project.mainTrack == nil { return [model.project.trimStart, model.project.trimEnd, model.playhead] }
        var points = [0.0, model.playhead]
        var position = 0.0
        for item in model.project.timelineItems { position += item.timelineDuration; points.append(position) }
        return points
    }

    private func layerTrack(start: Double, end: Double, title: String, color: Color) -> some View {
        GeometryReader { geometry in
            let left = min(1, max(0, (start - model.project.trimStart) / max(0.01, model.project.duration)))
            let right = min(1, max(left, (end - model.project.trimStart) / max(0.01, model.project.duration)))
            RoundedRectangle(cornerRadius: 5)
                .fill(color.opacity(0.45))
                .overlay(alignment: .leading) { Text(LocalizedStringKey(title)).font(.caption2.weight(.medium)).lineLimit(1).padding(.horizontal, 6) }
                .frame(width: max(8, geometry.size.width * (right - left)), height: 18)
                .offset(x: geometry.size.width * left)
        }.frame(height: 18)
    }

    private var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: VizSpacing.s4) {
                toolButton("Text", icon: .text, tool: .text)
                toolButton("Sticker", icon: .sticker, tool: .sticker)
                toolButton("Overlay", icon: .overlay, tool: .overlay)
                toolButton("Sound", icon: .sound, tool: .sound)
                if let selected = model.project.timelineItems.first(where: { $0.id == selectedMainItemID }) {
                    Button {
                        guard canSplit(selected) else { return }
                        if !model.splitMainVideo(id: selected.id, at: model.playhead) { model.errorMessage = String(localized: "Move the playhead inside this clip to split it.", table: "Viz25") }
                    } label: {
                        VStack(spacing: VizSpacing.s4) {
                            VizIcon(.trim, size: 20)
                            Text("Split", tableName: "Viz25").font(.caption2.weight(.medium))
                        }
                    }.buttonStyle(VizButtonStyles.Toolbar()).disabled(!canSplit(selected))
                    toolButton("Filters", icon: .filter, tool: .filters)
                    toolButton("Adjust", icon: .adjust, tool: .adjust)
                    toolButton("Speed", icon: .speed, tool: .speed, disabled: selected.kind != .video)
                    toolButton("Crop", icon: .rotate, tool: .rotate)
                    toolButton("Volume", icon: .volume, tool: .sound, disabled: selected.kind != .video)
                    Button {
                        model.deleteMainItem(id: selected.id)
                        selectedMainItemID = nil
                    } label: {
                        VStack(spacing: VizSpacing.s4) {
                            VizIcon(.delete, size: 20)
                            Text("Delete clip", tableName: "Viz25").font(.caption2.weight(.medium))
                        }
                    }.buttonStyle(VizButtonStyles.Toolbar())
                        .disabled(model.project.mainTrack == nil || model.project.timelineItems.count <= 1)
                } else if designConcept != .focus {
                    toolButton("Filters", icon: .filter, tool: .filters)
                    toolButton("Adjust", icon: .adjust, tool: .adjust)
                    toolButton("Speed", icon: .speed, tool: .speed)
                    toolButton("Crop", icon: .rotate, tool: .rotate)
                }
            }.padding(.horizontal, VizSpacing.s12)
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.x + geometry.containerSize.width <
                geometry.contentSize.width + geometry.contentInsets.trailing - 1
        } action: { _, hasMore in
            toolDockHasMore = hasMore
        }
        .frame(height: 62)
        .background(designConcept == .focus ? VizColors.backgroundPrimary : VizColors.surfaceElevated)
        .overlay(alignment: .trailing) {
            if toolDockHasMore {
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(VizColors.textSecondary).padding(.horizontal, 4).padding(.vertical, 6)
                    .background(VizColors.backgroundSecondary.opacity(0.95), in: Capsule())
                    .padding(.trailing, 3).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .accessibilityIdentifier("editor.toolDock")
    }
    private func toolButton(_ title: String, icon: VizIcon.Symbol, tool: EditorTool, disabled: Bool = false) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            activeTool = tool
        } label: {
            VStack(spacing: VizSpacing.s4) {
                VizIcon(icon, size: 20)
                if tool == .speed || tool == .rotate || title == "Volume" { Text(LocalizedStringKey(title), tableName: "Viz21").font(.caption2.weight(.medium)) }
                else { Text(LocalizedStringKey(title)).font(.caption2.weight(.medium)) }
            }
        }.buttonStyle(VizButtonStyles.Toolbar()).disabled(disabled)
    }
    private var filterControls: some View {
        VStack(spacing: 8) {
            ScrollViewReader { scroll in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: VizSpacing.s12) {
                        ForEach(FilterEngine.names, id: \.self) { name in
                            Button { editGrade { $0.filter = name } } label: {
                                VStack(spacing: 5) {
                                    FilterThumbnail(source: model.thumbnailData, name: name)
                                        .frame(width: 76, height: 60).clipShape(RoundedRectangle(cornerRadius: VizCorners.thumbnail))
                                        .overlay(alignment: .bottom) {
                                            if activeGrade.filter == name { Capsule().fill(VizColors.accent).frame(width: 20, height: 3).padding(.bottom, 3) }
                                        }
                                    Text(name).font(.caption2).lineLimit(2).multilineTextAlignment(.center).frame(width: 88, height: 30)
                                }
                            }.buttonStyle(.plain).id(name)
                        }
                    }.padding(.horizontal, VizSpacing.s16)
                }
                #if DEBUG
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("filtersEnd") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { scroll.scrollTo("Monolism", anchor: .trailing) }
                    }
                }
                #endif
            }
            HStack {
                Text("Intensity").font(.caption)
                Slider(value: Binding(get: { activeGrade.intensity }, set: { v in editGrade { $0.intensity = v } }), in: 0...1)
                Text("\(Int(activeGrade.intensity * 100))%").font(.caption.monospacedDigit()).frame(width: 42)
            }.padding(.horizontal, VizSpacing.s16)
            Button(model.before ? "Show edited" : "Show original") { model.toggleBefore() }.font(.caption).foregroundStyle(VizDesign.accent)
            if (model.project.mainTrack?.count ?? 0) > 1 {
                Toggle(isOn: $filterAll) { Text("Apply to all clips", tableName: "Viz29") }.font(VizTypography.label)
                    .tint(VizColors.accent).padding(.horizontal, VizSpacing.s16)
                if filterAll {
                    Text("The selected look will be applied to every clip.", tableName: "Viz29")
                        .font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, VizSpacing.s16)
                }
            }
        }
    }
    private var adjustmentControls: some View {
        ScrollView {
            VStack(spacing: VizSpacing.s12) {
                adjustment("Brightness", key: \.brightness)
                adjustment("Contrast", key: \.contrast)
                adjustment("Saturation", key: \.saturation)
                adjustment("Shadows", key: \.shadows)
                adjustment("Vibrance", key: \.vibrance)
                adjustment("Grain", key: \.grain, range: 0...10)
                adjustment("Softness", key: \.softness, range: 0...10)
            }.padding(.horizontal, VizSpacing.s16)
        }
    }
    private var speedControls: some View {
        VStack(alignment: .leading, spacing: VizSpacing.s16) {
            HStack {
                Text("Playback speed", tableName: "Viz21").font(VizTypography.sectionHeading)
                Spacer()
                Text(String(format: "%.2f×", currentSpeed)).font(VizTypography.timecode)
            }
            Slider(value: Binding(get: { log10(max(0.1, min(10, currentSpeed))) }, set: { setSpeed(pow(10, $0)) }), in: -1...1)
                .disabled(model.project.mainTrack != nil && activeMainItem?.kind == .image)
                .accessibilityValue(String(format: "%.2f×", currentSpeed))
            HStack {
                Text("0.1×"); Spacer(); Text("1×"); Spacer(); Text("10×")
            }.font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
            Button("Reset") { setSpeed(1) }.font(VizTypography.label).frame(minHeight: 44)
        }.padding(.horizontal, VizSpacing.s16)
    }
    private var currentSpeed: Double { model.project.mainTrack == nil ? model.project.speed : activeMainItem?.speed ?? 1 }
    private func setSpeed(_ speed: Double) {
        if model.project.mainTrack != nil, let item = activeMainItem { model.setMainSpeed(id: item.id, speed: speed) }
        else { model.change { $0.speed = min(10, max(0.1, speed)) } }
    }
    private var rotateControls: some View {
        VStack(alignment: .leading, spacing: VizSpacing.s16) {
            Text("Rotate video", tableName: "Viz21").font(VizTypography.sectionHeading)
            HStack(spacing: VizSpacing.s12) {
                Text("-180°").font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                Slider(value: Binding(get: {
                    let angle = (model.project.mainTrack == nil ? model.project.effectiveRotationDegrees : activeMainItem?.rotationDegrees ?? 0).truncatingRemainder(dividingBy: 360)
                    return angle > 180 ? angle - 360 : angle < -180 ? angle + 360 : angle
                }, set: { angle in
                    if model.project.mainTrack != nil, let item = activeMainItem { model.setMainRotation(id: item.id, degrees: angle) }
                    else { model.change { $0.rotationQuarterTurns = 0; $0.rotationDegrees = angle } }
                }), in: -180...180, step: 1)
                Text("180°").font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
            }
            HStack {
                Text("\(Int((model.project.mainTrack == nil ? model.project.effectiveRotationDegrees : activeMainItem?.rotationDegrees ?? 0).rounded()))°")
                    .font(VizTypography.timecode).monospacedDigit()
                Spacer()
                Button("Reset") {
                    if model.project.mainTrack != nil, let item = activeMainItem { model.setMainRotation(id: item.id, degrees: 0) }
                    else { model.change { $0.rotationQuarterTurns = 0; $0.rotationDegrees = 0 } }
                    UISelectionFeedbackGenerator().selectionChanged()
                }
                    .font(VizTypography.label).frame(minWidth: 64, minHeight: 44)
            }
            Text("Empty corners use a black background.", tableName: "Viz22").font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
        }.padding(.horizontal, VizSpacing.s16)
    }
    private func adjustment(_ label: String, key: WritableKeyPath<Adjustments, Double>, range: ClosedRange<Double> = -5...5) -> some View {
        HStack(spacing: VizSpacing.s8) {
            Text(label).font(.caption).frame(width: 76, alignment: .leading)
            Slider(value: Binding(get: { activeGrade.adjustments[keyPath: key] }, set: { v in editGrade { $0.adjustments[keyPath: key] = v } }), in: range)
            Text(String(format: "%.1f", activeGrade.adjustments[keyPath: key])).font(.caption.monospacedDigit()).frame(width: 34)
        }.frame(minHeight: 44)
    }
    private var exportSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VizSpacing.s16) {
                    Text("Resolution").font(VizTypography.sectionHeading)
                    HStack(spacing: VizSpacing.s8) {
                        resolutionButton("720p", size: 720)
                        resolutionButton("1080p", size: 1080)
                        resolutionButton("2K", size: 1440)
                        resolutionButton("4K", size: 2160)
                    }
                    if model.sourceShortSide > 0 && model.sourceShortSide < 720 {
                        resolutionButton("Original", size: max(2, Int(model.sourceShortSide / 2) * 2))
                    }
                    Text("Frame rate").font(VizTypography.sectionHeading)
                    HStack(spacing: VizSpacing.s8) {
                        fpsButton(24); fpsButton(30); fpsButton(60)
                    }
                    Text("Color", tableName: "Viz22").font(VizTypography.sectionHeading)
                    HStack(spacing: VizSpacing.s8) {
                        Text("SDR").font(VizTypography.label).frame(maxWidth: .infinity).frame(minHeight: 48)
                            .foregroundStyle(VizColors.accentForeground)
                            .background(VizColors.accent, in: RoundedRectangle(cornerRadius: VizCorners.button))
                        Text("HDR").font(VizTypography.label).frame(maxWidth: .infinity).frame(minHeight: 48)
                            .foregroundStyle(VizColors.disabled)
                            .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                            .accessibilityLabel(String(localized: "HDR export unavailable", table: "Viz22"))
                    }
                    if model.isExporting {
                        ProgressView(value: model.exportProgress)
                        Text("Exporting \(Int(model.exportProgress * 100))%").font(VizTypography.caption)
                        Button("Cancel export", role: .cancel) { model.cancelExport() }
                            .buttonStyle(VizButtonStyles.Secondary())
                    } else if model.exportURL != nil {
                        Button { Task { await model.saveToPhotos() } } label: {
                            Text(model.didSaveToPhotos ? "Saved to Photos" : "Save to Photos")
                        }.buttonStyle(VizButtonStyles.Primary()).disabled(model.didSaveToPhotos)
                        if let url = model.exportURL {
                            ShareLink(item: url) { Text("Share video") }.buttonStyle(VizButtonStyles.Secondary())
                        }
                    } else {
                        Button { Task { await model.export(size: exportSize, fps: exportFPS) } } label: {
                            Text("Export video")
                        }.buttonStyle(VizButtonStyles.Primary())
                    }
                    Button { withAnimation(.easeInOut(duration: 0.2)) { showExportDetails.toggle() } } label: {
                        HStack(spacing: VizSpacing.s4) {
                            Text("Export details", tableName: "Viz23")
                            Image(systemName: showExportDetails ? "chevron.up" : "chevron.down")
                        }.frame(maxWidth: .infinity, minHeight: 44)
                    }.font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                    if showExportDetails {
                        VStack(alignment: .leading, spacing: VizSpacing.s8) {
                            Text("\(outputDimensions.width) × \(outputDimensions.height) pixels")
                            if model.sourceShortSide > 0 && Double(exportSize) > model.sourceShortSide + 1 {
                                Text("Upscaled • extra pixels do not restore source detail", tableName: "Viz21")
                            }
                            if exportSize == 2160 {
                                Text("4K is available up to 30 FPS on this export pipeline.", tableName: "Viz21")
                            }
                            if let rate = model.sourceFrameRate {
                                Text("Source: about \(Int(rate.rounded())) FPS\(model.sourceHasHDR ? " • HDR" : "")")
                                if Double(exportFPS) > rate + 1 { Text("Some frames will repeat at this frame rate.") }
                            }
                            Text(model.sourceHasHDR ? String(localized: "HDR export is unavailable. This video will be converted to SDR.", table: "Viz22") : String(localized: "This video was captured in SDR. HDR cannot add missing detail.", table: "Viz22"))
                            Text("MP4 • H.264 • Rec.709 SDR", tableName: "Viz22")
                        }.font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                    }
                }.padding(VizSpacing.s16)
            }
                .navigationTitle("Export").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { showExport = false } } }
                .background(VizColors.backgroundPrimary)
                .foregroundStyle(VizColors.textPrimary)
                .onAppear { chooseSourceDefaults() }
                .onChange(of: model.sourceFrameRate) { _, _ in chooseSourceDefaults() }
                .onChange(of: model.sourceShortSide) { _, value in
                    if value > 0 { exportSize = value >= 1080 ? 1080 : value >= 720 ? 720 : max(2, Int(value / 2) * 2) }
                }
                .onChange(of: exportSize) { _, value in if value == 2160 && exportFPS == 60 { exportFPS = 30 } }
        }.presentationDetents([.height(560), .large]).preferredColorScheme(.dark)
    }
    private var outputDimensions: (width: Int, height: Int) {
        let ratio = max(0.1, model.displayAspectRatio)
        func even(_ value: Double) -> Int { Int((value / 2).rounded() * 2) }
        return ratio < 1 ? (exportSize, even(Double(exportSize) / ratio))
                         : (even(Double(exportSize) * ratio), exportSize)
    }
    private func resolutionButton(_ title: String, size: Int) -> some View {
        return Button { exportSize = size } label: {
            Text(title).font(VizTypography.label)
                .frame(maxWidth: .infinity).frame(height: 52)
                .background(exportSize == size ? VizColors.surfaceSelected : VizColors.surfaceElevated,
                            in: RoundedRectangle(cornerRadius: VizCorners.button))
                .overlay(RoundedRectangle(cornerRadius: VizCorners.button)
                    .stroke(exportSize == size ? VizColors.accent : VizColors.border, lineWidth: 1))
        }.buttonStyle(.plain)
    }
    private func chooseSourceDefaults() {
        if let rate = model.sourceFrameRate, rate > 0 {
            exportFPS = rate >= 59 ? 60 : rate >= 29 ? 30 : 24
        }
        if model.sourceShortSide > 0 {
            let side = model.sourceShortSide
            exportSize = side >= 1080 ? 1080 : side >= 720 ? 720 : max(2, Int(side / 2) * 2)
        }
    }
    private func fpsButton(_ value: Int) -> some View {
        Button { exportFPS = value } label: {
            Text("\(value) FPS").font(VizTypography.label)
                .frame(maxWidth: .infinity).frame(height: 48)
                .background(exportFPS == value ? VizColors.surfaceSelected : VizColors.surfaceElevated,
                            in: RoundedRectangle(cornerRadius: VizCorners.button))
                .overlay(RoundedRectangle(cornerRadius: VizCorners.button)
                    .stroke(exportFPS == value ? VizColors.accent : VizColors.border, lineWidth: 1))
        }.buttonStyle(.plain).disabled(exportSize == 2160 && value == 60)
            .opacity(exportSize == 2160 && value == 60 ? 0.45 : 1)
    }
    private func timecode(_ value: Double) -> String {
        let seconds = Int(max(0, value)); return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct FilterThumbnail: View {
    let source: Data?
    let name: String
    @State private var image: UIImage?
    @MainActor private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 32
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()
    var body: some View {
        ZStack {
            Rectangle().fill(.gray.opacity(0.3))
            if let image { Image(uiImage: image).resizable().scaledToFill() }
        }
        .task(id: "\(name)-\(source?.hashValue ?? 0)") {
            guard let source else { return }
            let key = "\(name)-\(source.hashValue)" as NSString
            if let cached = Self.cache.object(forKey: key) { image = cached; return }
            var sample = VideoProject(title: "Preview", mediaFilename: "", trimEnd: 1, sourceDuration: 1)
            sample.filter = name
            let worker = Task.detached(priority: .utility) { () -> Data? in
                guard !Task.isCancelled else { return nil }
                return FilterEngine.thumbnail(data: source, project: sample)
            }
            let data = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }
            if let data, let rendered = UIImage(data: data) {
                Self.cache.setObject(rendered, forKey: key, cost: rendered.cgImage.map { $0.bytesPerRow * $0.height } ?? data.count)
                image = rendered
            }
        }
    }
}

private struct LayerTimelineRow: View {
    let id: UUID
    let icon: VizIcon.Symbol
    let label: String
    let start: Double
    let end: Double
    let autoScrollDelta: CGFloat
    let onDragPosition: (CGFloat?) -> Void
    let range: ClosedRange<Double>
    let snapPoints: [Double]
    let tint: Color
    let selected: Bool
    let onMove: (Double) -> Void
    let onSelect: () -> Void
    let onResize: (Double, Double) -> Void
    let onBeginEdit: () -> Void
    let onEndEdit: () -> Void
    let onTrimActivity: (Bool, Double?, Double?) -> Void
    let onTrimProgress: (Double, Double) -> Void
    let onEdit: () -> Void
    let onReset: (() -> Void)?
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    @State private var dragOrigin: Double?
    @State private var moveTranslation: CGFloat = 0
    @State private var fingerTranslation: CGFloat = 0
    @State private var edgeOrigin: Double?
    @State private var trimmingStartEdge: Bool?
    @State private var trimFingerTranslation: CGFloat = 0
    @State private var trimDraft: ClosedRange<Double>?
    @GestureState private var trimGestureActive = false
    @GestureState private var moveGestureActive = false
#if DEBUG
    @State private var debugTrimTouch: CGPoint?
#endif

    var body: some View {
        GeometryReader { geometry in
                let duration = max(0.01, range.upperBound - range.lowerBound)
                let visibleStart = trimDraft?.lowerBound ?? start
                let visibleEnd = trimDraft?.upperBound ?? end
                let left = min(1, max(0, (visibleStart - range.lowerBound) / duration))
                let width = max(20, geometry.size.width * min(1, max(0.01, (visibleEnd - visibleStart) / duration)))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: VizCorners.extraSmall)
                        .fill(tint.opacity(selected || dragOrigin != nil ? 0.58 : 0.35))
                        .overlay(RoundedRectangle(cornerRadius: VizCorners.extraSmall)
                            .stroke(selected ? tint : tint.opacity(0.45), lineWidth: selected ? 2 : 1))
                        .overlay(alignment: .leading) {
                            HStack(spacing: VizSpacing.s4) {
                                VizIcon(icon, size: 15)
                                Text(label).font(VizTypography.caption).lineLimit(1)
                            }
                            .foregroundStyle(VizColors.textPrimary)
                            .padding(.horizontal, VizSpacing.s8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .overlay(alignment: .trailing) {
                            if let origin = dragOrigin {
                                Text(String(format: "%.1fs", origin + Double(moveTranslation / max(1, geometry.size.width)) * duration))
                                    .font(VizTypography.caption).monospacedDigit()
                                    .padding(.horizontal, 6).background(.black.opacity(0.7), in: Capsule())
                            } else if let draft = trimDraft, let origin = edgeOrigin {
                                Text(String(format: "%.1fs", origin == start ? draft.lowerBound : draft.upperBound))
                                    .font(VizTypography.caption).monospacedDigit()
                                    .padding(.horizontal, 6).background(.black.opacity(0.7), in: Capsule())
                            }
                        }
                        .frame(width: width, height: VizTimelineLayout.layerHeight)
                        .contentShape(Rectangle())
                        .offset(x: geometry.size.width * left + moveTranslation)
                        .opacity(dragOrigin == nil ? 1 : 0.8)
                        .simultaneousGesture(TapGesture().onEnded { onSelect() })
                        .highPriorityGesture(LongPressGesture(minimumDuration: 0.35).sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                            .updating($moveGestureActive) { value, active, _ in
                                if case .second(true, _) = value { active = true }
                            }
                            .onChanged { value in
                                guard case .second(true, let drag?) = value else { return }
                                if dragOrigin == nil {
#if DEBUG
                                    os_signpost(.event, log: vizInteractionLog, name: "Layer drag began")
                                    vizTrace("began id=\(id) start=\(start) end=\(end) location=\(drag.location) row=\(geometry.frame(in: .global)) width=\(width) left=\(left)")
#endif
                                    dragOrigin = start; onBeginEdit(); UISelectionFeedbackGenerator().selectionChanged()
                                }
                                onDragPosition(drag.location.x)
                                fingerTranslation = drag.translation.width
                                let length = max(0.05, end - start)
                                let proposed = VizTimelineLayout.movedStart(origin: dragOrigin ?? start, translation: drag.translation.width + autoScrollDelta, width: geometry.size.width, range: range, length: length)
                                let target = VizTimelineLayout.snappedStart(proposed, length: length, boundaries: snapPoints, tolerance: 5 * duration / max(1, geometry.size.width), range: range)
                                moveTranslation = CGFloat((target - (dragOrigin ?? start)) / duration) * geometry.size.width
#if DEBUG
                                os_signpost(.event, log: vizInteractionLog, name: "Layer drag state updated")
#endif
                            }.onEnded { value in
                                if case .second(true, let drag?) = value, let origin = dragOrigin {
                                    let length = max(0.05, end - start)
                                    let proposed = VizTimelineLayout.movedStart(origin: origin, translation: drag.translation.width + autoScrollDelta, width: geometry.size.width, range: range, length: length)
                                    let target = VizTimelineLayout.snappedStart(proposed, length: length, boundaries: snapPoints, tolerance: 5 * duration / max(1, geometry.size.width), range: range)
#if DEBUG
                                    vizTrace("commit origin=\(origin) fingerStart=\(drag.startLocation) fingerEnd=\(drag.location) translation=\(drag.translation.width) auto=\(autoScrollDelta) proposed=\(proposed) target=\(target)")
#endif
                                    onMove(target)
                                    onSelect()
                                }
                                dragOrigin = nil; moveTranslation = 0; fingerTranslation = 0; onDragPosition(nil); onEndEdit(); UISelectionFeedbackGenerator().selectionChanged()
                            })
                    if selected && dragOrigin == nil {
                        edgeHandle(isStart: true, short: width < 44, timelineWidth: geometry.size.width, duration: duration)
                            .offset(x: max(0, geometry.size.width * left - 18))
                        edgeHandle(isStart: false, short: width < 44, timelineWidth: geometry.size.width, duration: duration)
                            .offset(x: min(max(0, geometry.size.width - 44), geometry.size.width * left + width - 26))
                    }
                }
                .frame(width: geometry.size.width, alignment: .leading)
                .onChange(of: autoScrollDelta) { _, delta in
                    if let origin = dragOrigin {
                        let length = max(0.05, end - start)
                        let proposed = VizTimelineLayout.movedStart(origin: origin, translation: fingerTranslation + delta, width: geometry.size.width, range: range, length: length)
                        let target = VizTimelineLayout.snappedStart(proposed, length: length, boundaries: snapPoints, tolerance: 5 * duration / max(1, geometry.size.width), range: range)
                        moveTranslation = CGFloat((target - origin) / duration) * geometry.size.width
                    } else if let origin = edgeOrigin, let isStart = trimmingStartEdge {
                        let draft = proposedTrim(isStart: isStart, origin: origin, translation: trimFingerTranslation + delta, timelineWidth: geometry.size.width, duration: duration)
                        trimDraft = draft
                        onTrimProgress(draft.lowerBound, draft.upperBound)
                    }
                }
                .onChange(of: trimGestureActive) { wasActive, active in
                    guard wasActive, !active, edgeOrigin != nil else { return }
                    edgeOrigin = nil; trimmingStartEdge = nil; trimDraft = nil
#if DEBUG
                    debugTrimTouch = nil
#endif
                    onDragPosition(nil); onTrimActivity(false, nil, nil); onEndEdit()
                }
                .onChange(of: moveGestureActive) { wasActive, active in
                    guard wasActive, !active, dragOrigin != nil else { return }
#if DEBUG
                    vizTrace("gesture cancelled id=\(id)")
#endif
                    dragOrigin = nil; moveTranslation = 0; fingerTranslation = 0
                    onDragPosition(nil); onEndEdit()
                }
        }
        .foregroundStyle(VizColors.textPrimary)
        .frame(height: VizTimelineLayout.layerHeight)
#if DEBUG
        .overlay {
            GeometryReader { proxy in
                let duration = max(0.01, range.upperBound - range.lowerBound)
                let visibleStart = trimDraft?.lowerBound ?? start
                let visibleEnd = trimDraft?.upperBound ?? end
                let left = proxy.frame(in: .global).minX + proxy.size.width * CGFloat((visibleStart - range.lowerBound) / duration)
                let segmentWidth = max(20, proxy.size.width * CGFloat((visibleEnd - visibleStart) / duration))
                Color.clear.frame(width: 1, height: 1)
                    .onChange(of: trimDraft) { _, _ in
                        VizTrimDiagnostics.record("layer_layout id=\(id) left=\(left) right=\(left + segmentWidth) start=\(visibleStart) end=\(visibleEnd)")
                    }
                if let touch = debugTrimTouch, ProcessInfo.processInfo.arguments.contains("-VizTrimEvidence") {
                    Circle().fill(.white.opacity(0.55)).overlay(Circle().stroke(.black, lineWidth: 2))
                        .frame(width: 24, height: 24)
                        .position(x: touch.x - proxy.frame(in: .global).minX, y: touch.y - proxy.frame(in: .global).minY)
                }
            }.allowsHitTesting(false)
        }
#endif
        .onDisappear {
            if dragOrigin != nil { onDragPosition(nil); dragOrigin = nil; onEndEdit() }
            if edgeOrigin != nil { edgeOrigin = nil; trimmingStartEdge = nil; trimDraft = nil; onDragPosition(nil); onTrimActivity(false, nil, nil); onEndEdit() }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("Edit") { onEdit() }
            if let onReset { Button("Reset transform") { onReset() } }
            Button("Duplicate") { onDuplicate() }
            Button("Delete", role: .destructive) { onDelete() }
        }
        .accessibilityHidden(true)
        .overlay(alignment: .leading) {
            GeometryReader { geometry in
                let duration = max(0.01, range.upperBound - range.lowerBound)
                let left = min(1, max(0, (start - range.lowerBound) / duration))
                let width = max(20, geometry.size.width * min(1, max(0.01, (end - start) / duration)))
                ZStack(alignment: .leading) {
                    Color.clear.frame(width: width, height: VizTimelineLayout.layerHeight)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(label)
                        .accessibilityValue(String(format: "%.3f,%.3f", start, end))
                        .accessibilityIdentifier("timeline.layer.\(id.uuidString)")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { onSelect() }
                        .accessibilityActions {
                            Button("Edit", action: onEdit)
                            if let onReset { Button("Reset transform", action: onReset) }
                            Button("Duplicate", action: onDuplicate)
                            Button("Delete", role: .destructive, action: onDelete)
                        }
                        .offset(x: geometry.size.width * left + moveTranslation)
                    if selected && dragOrigin == nil {
                        accessibleEdge(isStart: true)
                            .offset(x: max(0, geometry.size.width * left - 18))
                        accessibleEdge(isStart: false)
                            .offset(x: min(max(0, geometry.size.width - 44), geometry.size.width * left + width - 26))
                    }
                }.frame(width: geometry.size.width, alignment: .leading)
            }
            .allowsHitTesting(false)
        }
    }

    private func accessibleEdge(isStart: Bool) -> some View {
        Color.clear.frame(width: 44, height: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isStart ? String(localized: "Trim layer start", table: "Viz25") : String(localized: "Trim layer end", table: "Viz25"))
            .accessibilityValue(String(format: "%.2f", isStart ? start : end))
            .accessibilityIdentifier("timeline.layer.\(id.uuidString).trim.\(isStart ? "start" : "end")")
            .accessibilityAdjustableAction { direction in
                let delta = direction == .increment ? 0.1 : -0.1
                onBeginEdit()
                if isStart { onResize(min(max(range.lowerBound, start + delta), end - 0.05), end) }
                else { onResize(start, max(start + 0.05, min(range.upperBound, end + delta))) }
                onEndEdit()
            }
    }

    private func proposedTrim(isStart: Bool, origin: Double, translation: CGFloat, timelineWidth: CGFloat, duration: Double) -> ClosedRange<Double> {
        let proposed = origin + Double(translation / max(1, timelineWidth)) * duration
        return isStart
            ? min(max(range.lowerBound, proposed), end - 0.05)...end
            : start...max(start + 0.05, min(range.upperBound, proposed))
    }

    private func edgeHandle(isStart: Bool, short: Bool, timelineWidth: CGFloat, duration: Double) -> some View {
        ZStack {
            Color.clear.frame(width: 44, height: 44)
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 6, height: 29)
        }
        .contentShape(LayerHandleHitShape(isStart: isStart, short: short))
        .highPriorityGesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($trimGestureActive) { _, active, _ in active = true }
            .onChanged { value in
#if DEBUG
                debugTrimTouch = value.location
                VizTrimDiagnostics.record("layer_touch id=\(id) edge=\(isStart ? "start" : "end") x=\(value.location.x) y=\(value.location.y) translation=\(value.translation.width) scrollDelta=\(autoScrollDelta)")
#endif
                if edgeOrigin == nil {
                    edgeOrigin = isStart ? start : end; trimmingStartEdge = isStart
                    onBeginEdit(); onTrimActivity(true, start, end)
                }
                onDragPosition(value.location.x)
                trimFingerTranslation = value.translation.width
                let draft = proposedTrim(isStart: isStart, origin: edgeOrigin ?? (isStart ? start : end), translation: value.translation.width + autoScrollDelta, timelineWidth: timelineWidth, duration: duration)
                trimDraft = draft
#if DEBUG
                VizTrimDiagnostics.record("layer_draft id=\(id) start=\(draft.lowerBound) end=\(draft.upperBound)")
#endif
                onTrimProgress(draft.lowerBound, draft.upperBound)
            }
            .onEnded { value in
                if let origin = edgeOrigin {
                    let result = proposedTrim(isStart: isStart, origin: origin, translation: value.translation.width + autoScrollDelta, timelineWidth: timelineWidth, duration: duration)
                    onResize(result.lowerBound, result.upperBound)
                    edgeOrigin = nil; trimmingStartEdge = nil; trimDraft = nil
#if DEBUG
                    debugTrimTouch = nil
                    VizTrimDiagnostics.record("layer_release id=\(id) x=\(value.location.x) start=\(result.lowerBound) end=\(result.upperBound)")
#endif
                    onDragPosition(nil); onEndEdit(); onTrimActivity(false, result.lowerBound, result.upperBound)
#if DEBUG
                    VizTrimDiagnostics.flush()
#endif
                    UISelectionFeedbackGenerator().selectionChanged()
                }
            })
        .accessibilityLabel(isStart ? String(localized: "Trim layer start", table: "Viz25") : String(localized: "Trim layer end", table: "Viz25"))
        .accessibilityIdentifier("timeline.layer.\(id.uuidString).trim.\(isStart ? "start" : "end")")
    }

}

nonisolated private struct LayerHandleHitShape: Shape {
    let isStart: Bool
    let short: Bool
    func path(in rect: CGRect) -> Path {
        guard short else { return Path(rect) }
        let width = min(20, rect.width / 2)
        return Path(CGRect(x: isStart ? rect.minX : rect.maxX - width,
                           y: rect.minY, width: width, height: rect.height))
    }
}

private struct StickerSelectionHandle: View {
    let layer: StickerLayer
    let videoSize: CGSize
    let selected: Bool
    let onEdit: ((inout StickerLayer) -> Void) -> Void
    let onSelect: () -> Void
    @State private var dragOrigin: CGPoint?
    @State private var sizeOrigin: Double?
    @State private var rotationOrigin: Double?

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .stroke(selected ? Color.mint : Color.white.opacity(0.5), lineWidth: selected ? 2 : 1)
            .frame(width: max(44, videoSize.width * layer.width), height: max(44, videoSize.width * layer.width))
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
            .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { value in
                    onSelect()
                    if dragOrigin == nil { dragOrigin = CGPoint(x: layer.centerX, y: layer.centerY) }
                    let origin = dragOrigin ?? CGPoint(x: layer.centerX, y: layer.centerY)
                    onEdit { item in
                        item.centerX = min(1, max(0, origin.x + value.translation.width / max(1, videoSize.width)))
                        item.centerY = min(1, max(0, origin.y + value.translation.height / max(1, videoSize.height)))
                    }
                }.onEnded { _ in dragOrigin = nil; UISelectionFeedbackGenerator().selectionChanged() })
            .simultaneousGesture(MagnifyGesture()
                .onChanged { value in
                    onSelect()
                    if sizeOrigin == nil { sizeOrigin = layer.width }
                    onEdit { $0.width = min(0.8, max(0.1, (sizeOrigin ?? layer.width) * value.magnification)) }
                }.onEnded { _ in sizeOrigin = nil })
            .simultaneousGesture(RotateGesture()
                .onChanged { value in
                    onSelect()
                    if rotationOrigin == nil { rotationOrigin = layer.rotation }
                    onEdit { $0.rotation = (rotationOrigin ?? layer.rotation) + value.rotation.degrees }
                }.onEnded { _ in rotationOrigin = nil })
            .accessibilityLabel("Move, resize or rotate \(layer.name)")
    }
}

private struct OverlaySelectionHandle: View {
    let layer: ImageOverlayLayer
    let videoSize: CGSize
    let selected: Bool
    let onEdit: ((inout ImageOverlayLayer) -> Void) -> Void
    let onSelect: () -> Void
    @State private var dragOrigin: CGPoint?
    @State private var scaleOrigin: Double?
    @State private var rotationOrigin: Double?

    var body: some View {
        RoundedRectangle(cornerRadius: VizCorners.small)
            .stroke(selected ? VizColors.accent : .clear, lineWidth: 2)
            .frame(width: max(44, videoSize.width * layer.width), height: max(44, videoSize.width * layer.width))
            .rotationEffect(.degrees(layer.rotation))
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
            .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { value in
                    onSelect()
                    if dragOrigin == nil { dragOrigin = CGPoint(x: layer.centerX, y: layer.centerY) }
                    let origin = dragOrigin ?? CGPoint(x: layer.centerX, y: layer.centerY)
                    onEdit { item in
                        item.centerX = min(1, max(0, origin.x + value.translation.width / max(1, videoSize.width)))
                        item.centerY = min(1, max(0, origin.y + value.translation.height / max(1, videoSize.height)))
                    }
                }.onEnded { _ in dragOrigin = nil; UISelectionFeedbackGenerator().selectionChanged() })
            .simultaneousGesture(MagnifyGesture()
                .onChanged { value in
                    onSelect()
                    if scaleOrigin == nil { scaleOrigin = layer.width }
                    onEdit { $0.width = min(1, max(0.1, (scaleOrigin ?? layer.width) * value.magnification)) }
                }.onEnded { _ in scaleOrigin = nil })
            .simultaneousGesture(RotateGesture()
                .onChanged { value in
                    onSelect()
                    if rotationOrigin == nil { rotationOrigin = layer.rotation }
                    onEdit { $0.rotation = (rotationOrigin ?? layer.rotation) + value.rotation.degrees }
                }.onEnded { _ in rotationOrigin = nil })
            .accessibilityLabel("Move, resize or rotate photo")
    }
}

private struct TextSelectionHandle: View {
    let layer: TextLayer
    let videoSize: CGSize
    let selected: Bool
    let onEdit: ((inout TextLayer) -> Void) -> Void
    let onSelect: () -> Void
    @State private var dragOrigin: CGPoint?
    @State private var scaleOrigin: Double?
    @State private var rotationOrigin: Double?

    var body: some View {
        let textHeight = CGFloat(layer.fontSize * layer.scale) * videoSize.width / 1080
        RoundedRectangle(cornerRadius: VizCorners.small)
            .stroke(selected ? VizColors.accent : .clear, lineWidth: 2)
            .frame(width: max(80, min(videoSize.width * 0.85, CGFloat(layer.text.count) * textHeight * 0.55)),
                   height: max(44, textHeight * 1.5))
            .rotationEffect(.degrees(layer.rotation))
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
            .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { value in
                    onSelect()
                    if dragOrigin == nil { dragOrigin = CGPoint(x: layer.centerX, y: layer.centerY) }
                    let origin = dragOrigin ?? CGPoint(x: layer.centerX, y: layer.centerY)
                    onEdit { item in
                        item.centerX = min(1, max(0, origin.x + value.translation.width / max(1, videoSize.width)))
                        item.centerY = min(1, max(0, origin.y + value.translation.height / max(1, videoSize.height)))
                    }
                }.onEnded { _ in dragOrigin = nil; UISelectionFeedbackGenerator().selectionChanged() })
            .simultaneousGesture(MagnifyGesture()
                .onChanged { value in
                    onSelect()
                    if scaleOrigin == nil { scaleOrigin = layer.scale }
                    onEdit { $0.scale = min(3, max(0.3, (scaleOrigin ?? layer.scale) * value.magnification)) }
                }.onEnded { _ in scaleOrigin = nil })
            .simultaneousGesture(RotateGesture()
                .onChanged { value in
                    onSelect()
                    if rotationOrigin == nil { rotationOrigin = layer.rotation }
                    onEdit { $0.rotation = (rotationOrigin ?? layer.rotation) + value.rotation.degrees }
                }.onEnded { _ in rotationOrigin = nil })
            .accessibilityLabel("Move, resize or rotate text")
    }
}

private struct TrimRangeControl: View {
    let frames: [UIImage]
    let start: Double
    let end: Double
    let duration: Double
    let onChange: (Bool, Double) -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let left = width * start / max(0.1, duration)
            let right = width * end / max(0.1, duration)
            ZStack(alignment: .leading) {
                HStack(spacing: 1) {
                    ForEach(0..<8, id: \.self) { index in
                        Group {
                            if index < frames.count {
                                Image(uiImage: frames[index]).resizable().scaledToFill()
                            } else { Rectangle().fill(.gray.opacity(0.4)) }
                        }
                        .frame(maxWidth: .infinity).frame(height: 62).clipped()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                Color.black.opacity(0.68).frame(width: max(0, left), height: 62)
                Color.black.opacity(0.68).frame(width: max(0, width - right), height: 62).offset(x: right)
                RoundedRectangle(cornerRadius: 5).stroke(VizDesign.accent, lineWidth: 3)
                    .frame(width: max(1, right - left), height: 66).offset(x: left)
                handle(isStart: true, x: left, width: width)
                handle(isStart: false, x: right, width: width)
            }
            .frame(height: 76)
            .coordinateSpace(name: "trimTrack")
        }
    }

    private func handle(isStart: Bool, x: CGFloat, width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(VizDesign.accent)
            .frame(width: 16, height: 74)
            .overlay(RoundedRectangle(cornerRadius: 2).fill(.black.opacity(0.65)).frame(width: 3, height: 24))
            .frame(width: 44, height: 82)
            .contentShape(Rectangle())
            .offset(x: x - 22)
            .accessibilityLabel(isStart ? "Start trim handle" : "End trim handle")
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("trimTrack"))
                .onChanged { value in onChange(isStart, duration * min(1, max(0, value.location.x / width))) }
                .onEnded { _ in UISelectionFeedbackGenerator().selectionChanged() })
    }
}
