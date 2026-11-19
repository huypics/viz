import SwiftUI
import AVKit
import UniformTypeIdentifiers
import PhotosUI
import Metal
import MetalPetal

/// Shared tokens for the editing workspace; media pixels are never tinted.
enum VizWorkspaceStyle {
    static let background = Color(uiColor: .systemBackground)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let accent = VizDesignMetrics.accent
    static let corner = VizDesignMetrics.controlRadius
    static let spacing: CGFloat = 8
}

/// Free Hugeicons Stroke Rounded, bundled as template vectors.
enum VizIcon: String {
    case split = "scissor", trim = "sliders-horizontal", speed = "dashboard-speed-01"
    case frame = "crop", adjust = "settings-01", duplicate = "copy-01", delete = "delete-01"
    case audio = "music-note-01", image = "image-01", add = "add-01", undo = "undo-02", redo = "redo-02"
    case play = "play", pause = "pause", film = "film-01", more = "more-horizontal"
    case earlier = "arrow-left-01", later = "arrow-right-01", volume = "volume-01", mute = "volume-off"
    case layers = "layers-01", done = "tick-01", zoom = "zoom-in-area"
    var image: Image { Image("huge-" + rawValue).renderingMode(.template) }
}

private struct VizToolLabel: View {
    let title: String
    let icon: VizIcon
    var body: some View {
        Label { Text(title) } icon: { icon.image.resizable().scaledToFit().frame(width: 22, height: 22) }
    }
}

private struct WorkspaceToolStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.lineLimit(1).padding(.horizontal, 8).frame(minHeight: 52)
            .background(configuration.isPressed ? VizWorkspaceStyle.surface : .clear, in: RoundedRectangle(cornerRadius: VizWorkspaceStyle.corner))
            .foregroundStyle(enabled ? Color.white : Color.white.opacity(0.35))
            .contentShape(Rectangle())
    }
}

private struct ImportToolLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 2) {
            configuration.icon.font(.system(size: 15, weight: .medium))
            configuration.title.font(.caption2.weight(.medium)).lineLimit(1)
        }
    }
}

private struct ContextToolLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 4) {
            configuration.icon.font(.system(size: 18, weight: .medium))
            configuration.title.font(.caption2.weight(.medium)).lineLimit(1)
        }
    }
}

private struct ContextToolWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = 72
}

private extension EnvironmentValues {
    var contextToolWidth: CGFloat {
        get { self[ContextToolWidthKey.self] }
        set { self[ContextToolWidthKey.self] = newValue }
    }
}

private struct ContextToolStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.contextToolWidth) private var width
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(width: width, height: 52)
            .foregroundStyle(enabled ? Color.white : Color.white.opacity(0.35))
            .background(configuration.isPressed ? VizWorkspaceStyle.surface : .clear,
                        in: RoundedRectangle(cornerRadius: VizWorkspaceStyle.corner))
            .contentShape(Rectangle())
    }
}

private struct TimelineCenterPlayhead: View {
    var body: some View {
        Rectangle()
            .fill(VizWorkspaceStyle.accent)
            .frame(width: 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct TimelineEditorView: View {
    @StateObject private var model: TimelineEditorModel
    @State private var projectTitle = "Edit"
    private let projectID: UUID?
    init(directory: URL? = nil, projectID: UUID? = nil) {
        _model = StateObject(wrappedValue: TimelineEditorModel(directory: directory, projectID: projectID))
        self.projectID = projectID
    }
    @State private var pickingVideo = false
    @State private var pickingAudio = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var photosImporting = false
    @State private var photoImportTask: Task<Void, Never>?
    @State private var pointsPerSecond = 40.0
    @State private var showingTimelineZoom = false
    @State private var exactSeekText = ""
    @State private var timelineViewportWidth: CGFloat = 0
    @State private var adjusting = false
    @State private var showingFilterPicker = false
    @State private var framingClip: ProjectClip?
    @State private var speedClip: ProjectClip?
    @State private var precisionTrimClip: ProjectClip?
    @State private var editingAudio: ProjectAudio?
    @State private var editingSourceAudio: ProjectClip?
    @State private var selectedAudio: UUID?
    @State private var audioToDelete: ProjectAudio?
    @State private var editingOverlay: ProjectOverlay?
    @State private var overlayToDelete: ProjectOverlay?
    @State private var selectedOverlay: UUID?
    @State private var pickingOverlay = false
    private var previewAspectRatio: CGFloat {
        max(0.5, min(2.4, CGFloat((model.project.canvas?.width ?? 16) / (model.project.canvas?.height ?? 9))))
    }
    private var previewHeight: CGFloat {
        min(max(120, (UIScreen.main.bounds.width - 40) / previewAspectRatio), UIScreen.main.bounds.height * 0.40)
    }
    private var visibleTimelineLayerCount: Int { min(2, model.project.audio.count + (model.project.overlays ?? []).count) }
    private var visibleTimelineHeight: CGFloat { min(200, CGFloat(100 + visibleTimelineLayerCount * 50)) }
    /// Keep an edited audio edge reachable without moving the playhead when it
    /// already fits inside the current viewport.
    private func revealAudioEndIfNeeded(_ id: UUID) {
        guard timelineViewportWidth > 72, pointsPerSecond > 0,
              let audio = model.project.audio.first(where: { $0.id == id }) else { return }
        let end = audio.timelineStart.time.seconds + audio.duration.time.seconds
        let visibleHalf = Double(timelineViewportWidth / 2 - 36) / pointsPerSecond
        if end > model.playhead + visibleHalf { model.seek(end - visibleHalf) }
    }
    var body: some View {
        VStack(spacing: VizWorkspaceStyle.spacing) {
            if !model.project.clips.isEmpty {
                VideoPlayer(player: model.player)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(previewAspectRatio, contentMode: .fit)
                    .frame(height: previewHeight)
                    .clipShape(RoundedRectangle(cornerRadius: VizDesignMetrics.cardRadius, style: .continuous))
                    .overlay { TimelineStillPreviewOverlay(preview: model.stillPreview, player: model.player, isPlaying: model.isPlaying) }
                    // Interaction outlines and handles must remain visible above
                    // the paused image; content itself is composited only once.
                    .overlay { TimelineOverlayCanvas(model: model, selected: $selectedOverlay) }
                    .overlay {
                        if model.isPlaying {
                            Button { model.player.pause() } label: {
                                VizIcon.pause.image.resizable().scaledToFit().frame(width: 20, height: 20).padding(10).background(.black.opacity(0.75), in: Circle())
                            }
                            .accessibilityLabel("Pause")
                            .accessibilityIdentifier("timeline.preview.pause")
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if model.seekFailed {
                            Text("Unable to seek. Try again.").font(.caption).padding(6)
                                .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                                .accessibilityIdentifier("timeline.seek.failed")
                                .allowsHitTesting(false)
                        }
                    }
                HStack(spacing: 8) {
                    Text("\(model.playhead, specifier: "%.1f") s").font(.caption.monospacedDigit()).accessibilityIdentifier("timeline.time")
                        .accessibilityValue(String(format: "%.3f", model.playhead))
                    Text("/ \(model.timelineDuration, specifier: "%.1f") s").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    Button { exactSeekText = String(format: "%.3f", model.playhead); showingTimelineZoom = true } label: {
                        Image(systemName: "magnifyingglass").frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Timeline zoom and exact time")
                    .accessibilityValue("\(Int((pointsPerSecond / 40 * 100).rounded())) percent")
                    .accessibilityIdentifier("timeline.zoom.open")
                    .popover(isPresented: $showingTimelineZoom) {
                        VStack(spacing: 12) {
                            Text("Timeline zoom").font(.headline)
                            Slider(value: $pointsPerSecond, in: 25...100).accessibilityLabel("Timeline zoom").accessibilityIdentifier("timeline.zoom")
                            TextField("Go to time in seconds", text: $exactSeekText).keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("timeline.seek.exact")
                            Button("Go") {
                                guard let seconds = Double(exactSeekText.replacingOccurrences(of: ",", with: ".")), seconds.isFinite,
                                      (0...model.timelineDuration).contains(seconds) else { return }
                                showingTimelineZoom = false; model.seek(seconds)
                            }
                            Button("Done") { showingTimelineZoom = false }.accessibilityIdentifier("timeline.zoom.done")
                        }.padding().frame(width: 250).presentationCompactAdaptation(.popover)
                    }
                    Button {
                        precisionTrimClip = model.project.clips.first(where: { $0.id == model.selected })
                    } label: {
                        VizIcon.trim.image.resizable().scaledToFit().frame(width: 20, height: 20)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .disabled(model.selected == nil || model.busy)
                    .accessibilityLabel("Precision trim")
                    .accessibilityIdentifier("timeline.precisionTrim")
                    Menu {
                        Button("9:16") { Task { await model.setCanvasAspect(width: 9, height: 16) } }
                        Button("16:9") { Task { await model.setCanvasAspect(width: 16, height: 9) } }
                        Button("1:1") { Task { await model.setCanvasAspect(width: 1, height: 1) } }
                    } label: {
                        VizIcon.frame.image.resizable().scaledToFit().frame(width: 20, height: 20)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }.disabled(model.busy).accessibilityLabel("Canvas").accessibilityIdentifier("timeline.canvas")
                }
                CenteredTimelineViewport(time: model.playhead, duration: model.timelineDuration,
                                         pointsPerSecond: pointsPerSecond,
                                         contentHeight: CGFloat(70 + (model.project.audio.count + (model.project.overlays ?? []).count) * 46),
                                         onSeek: model.seek, onZoom: { pointsPerSecond = $0 }, onTrackingChanged: model.setScrubbing,
                                         onViewportWidth: { timelineViewportWidth = $0 }) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 0) {
                            ForEach(Array(model.project.clips.enumerated()), id: \.element.id) { index, clip in
                                TimelineClipView(clip: clip, sourceURL: model.mediaURL(for: clip), index: index,
                                    width: max(1, clip.timelineDuration.seconds * pointsPerSecond),
                                    selected: model.selected == clip.id,
                                    select: { selectedOverlay = nil; selectedAudio = nil; model.selected = clip.id; model.focusSelectedClip() },
                                    reorder: { id in Task { await model.reorder(id, before: clip.id) } },
                                    trim: { start, delta in await model.trim(clip.id, startEdge: start, delta: delta) })
                            }
                        }
                        ForEach(model.project.audio) { audio in
                            HStack(spacing: 0) {
                                Color.clear.frame(width: max(0, audio.timelineStart.time.seconds * pointsPerSecond), height: 35)
                                TimelineAudioView(audio: audio, pointsPerSecond: pointsPerSecond,
                                                  selected: selectedAudio == audio.id,
                                                  select: { selectedOverlay = nil; model.selected = nil; selectedAudio = audio.id }, move: { delta in
                                    await model.moveAudio(audio.id, delta: delta)
                                    revealAudioEndIfNeeded(audio.id)
                                }, trim: { start, delta in await model.trimAudio(audio.id, startEdge: start, delta: delta) })
                            }.frame(height: 44)
                        }
                        ForEach(model.project.overlays ?? []) { overlay in
                            HStack(spacing: 0) {
                                Color.clear.frame(width: max(0, overlay.start.time.seconds * pointsPerSecond), height: 35)
                                TimelineOverlayTrack(overlay: overlay, pointsPerSecond: pointsPerSecond,
                                    select: { selectedAudio = nil; selectedOverlay = overlay.id; editingOverlay = overlay },
                                    move: { delta in await model.shiftOverlayTime(overlay.id, delta: delta) },
                                    trim: { start, delta in await model.trimOverlayTime(overlay.id, startEdge: start, delta: delta) })
                            }.frame(height: 44)
                        }
                    }
                }
                // Keep the main track and up to two layer rows visible. More
                // layers remain reachable by scrolling within the viewport.
                // Reserve room for the ruler and up to two complete layer
                // rows. Additional layers scroll within the viewport.
                .frame(height: visibleTimelineHeight)
                .overlay { TimelineCenterPlayhead() }

                if let selected = model.project.clips.first(where: { $0.id == model.selected }), selected.originalImage != nil {
                    HStack {
                        Text("Photo: \(selected.duration.time.seconds, specifier: "%.1f") s")
                            .accessibilityIdentifier("timeline.photo.duration")
                        Button("− 0.5 s") { Task { await model.changePhotoDuration(selected.id, delta: -0.5) } }
                            .accessibilityIdentifier("timeline.photo.shorten")
                        Button("+ 0.5 s") { Task { await model.changePhotoDuration(selected.id, delta: 0.5) } }
                            .accessibilityIdentifier("timeline.photo.extend")
                        Button("Duplicate") { Task { await model.duplicateSelected() } }
                            .accessibilityIdentifier("timeline.photo.duplicate")
                    }.font(.caption).disabled(model.busy)
                }
                GeometryReader { toolbarGeometry in
                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: 8) {
                        if model.selected == nil {
                            Button { pickingVideo = true } label: { VizToolLabel(title: "Add video", icon: .add) }
                                .disabled(model.busy || photosImporting).accessibilityIdentifier("timeline.addVideo")
                            PhotosPicker(selection: $photoSelection, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .any(of: [.videos, .images])) {
                                VizToolLabel(title: "Photos", icon: .image)
                            }
                            .disabled(model.busy || photosImporting).accessibilityIdentifier("timeline.photos")
                            .accessibilityLabel("Add photos and videos")
                            Button { pickingAudio = true } label: { VizToolLabel(title: "Add audio", icon: .audio) }
                                .disabled(model.busy || photosImporting || model.project.clips.isEmpty)
                                .accessibilityIdentifier("timeline.addAudio")
                        }
                        if let selected = model.project.clips.first(where: { $0.id == model.selected }) {
                        Button { Task { await model.splitSelected() } } label: { VizToolLabel(title: "Split", icon: .split) }.disabled(!model.canSplit || model.busy)
                    Button { precisionTrimClip = selected } label: { VizToolLabel(title: "Trim", icon: .trim) }
                        .disabled(model.busy).accessibilityIdentifier("timeline.tool.trim")
                    if selected.originalImage == nil {
                        Button { speedClip = selected } label: { VizToolLabel(title: "Speed", icon: .speed) }
                            .disabled(model.busy).accessibilityIdentifier("timeline.speed")
                    }
                    Button {
                        if let clip = model.project.clips.first(where: { $0.id == model.selected }) { model.player.pause(); model.focusSelectedClip(); framingClip = clip }
                    } label: { VizToolLabel(title: "Frame", icon: .frame) }.disabled(model.selected == nil || model.busy).accessibilityIdentifier("timeline.frame")
                    Button { model.focusSelectedClip(); adjusting = true } label: { VizToolLabel(title: "Adjust", icon: .adjust) }
                        .disabled(model.selected == nil || model.busy)
                        .accessibilityLabel("Adjust selected clip")
                        .accessibilityIdentifier("timeline.adjust")
                    Button { showingFilterPicker = true } label: { VizToolLabel(title: "Filters", icon: .adjust) }
                        .disabled(model.busy).accessibilityIdentifier("timeline.filters")
                        if selected.originalImage == nil {
                            Button { Task { await model.duplicateSelected() } } label: { VizToolLabel(title: "Duplicate", icon: .duplicate) }.disabled(model.busy)
                        }
                        Button { if let id = model.selected { Task { await model.move(id, by: -1) } } } label: { VizToolLabel(title: "Earlier", icon: .earlier) }.disabled(!model.canMoveEarlier || model.busy).accessibilityLabel("Move earlier")
                        Button { if let id = model.selected { Task { await model.move(id, by: 1) } } } label: { VizToolLabel(title: "Later", icon: .later) }.disabled(!model.canMoveLater || model.busy).accessibilityLabel("Move later")
                        Button { Task { await model.deleteSelected() } } label: { VizToolLabel(title: "Delete", icon: .delete) }.disabled(model.project.clips.count < 2 || model.busy)
                        }
                    if let id = selectedOverlay, let layer = model.project.overlays?.first(where: { $0.id == id }) {
                        Button { editingOverlay = layer } label: { VizToolLabel(title: "Edit", icon: .adjust) }.accessibilityLabel("Edit overlay")
                        Button { Task { await model.duplicateOverlay(id) } } label: { VizToolLabel(title: "Duplicate", icon: .duplicate) }.disabled(model.busy).accessibilityLabel("Duplicate overlay")
                        Button(role: .destructive) { overlayToDelete = layer } label: { VizToolLabel(title: "Delete", icon: .delete) }.disabled(model.busy).accessibilityLabel("Delete overlay")
                    }
                    if let id = selectedAudio, let audio = model.project.audio.first(where: { $0.id == id }) {
                        Button { editingAudio = audio } label: { VizToolLabel(title: "Mix", icon: .adjust) }
                            .disabled(model.busy).accessibilityLabel("Edit selected audio")
                            .accessibilityIdentifier("timeline.audio.edit")
                        Button {
                            var mix = audio.mix ?? AudioClipMix()
                            mix.muted.toggle()
                            Task { await model.setAudioMix(id, mix: mix) }
                        } label: { VizToolLabel(title: (audio.mix?.muted ?? false) ? "Unmute" : "Mute", icon: (audio.mix?.muted ?? false) ? .volume : .mute) }
                            .disabled(model.busy).accessibilityIdentifier("timeline.audio.mute")
                        Button(role: .destructive) { audioToDelete = audio } label: { VizToolLabel(title: "Delete", icon: .delete) }
                            .disabled(model.busy).accessibilityLabel("Delete selected audio")
                            .accessibilityIdentifier("timeline.audio.delete")
                    }
                    if !model.project.audio.isEmpty || model.selected != nil {
                        Menu {
                            if let id = model.selected {
                                Button("Selected video audio") {
                                    Task {
                                        if await model.sourceHasAudio(id) {
                                            if model.selected == id { editingSourceAudio = model.project.clips.first(where: { $0.id == id }) }
                                        } else if model.error == nil {
                                            model.error = "This clip has no source audio."
                                        }
                                    }
                                }.accessibilityIdentifier("timeline.sourceAudio")
                            }
                            ForEach(Array(model.project.audio.enumerated()), id: \.element.id) { index, audio in
                                Button("Audio \(index + 1)") { editingAudio = audio }
                            }
                        } label: { VizToolLabel(title: "Audio", icon: .audio) }
                        .disabled(model.busy).accessibilityLabel("Audio controls").accessibilityIdentifier("timeline.audioControls")
                    }
                    Menu {
                        Button("Add text") {
                            editingOverlay = ProjectOverlay(id: UUID(), content: .text, value: "", start: ProjectTime(.zero), duration: ProjectTime(CMTime(seconds: min(3, model.timelineDuration), preferredTimescale: 60000)))
                        }
                        Button("Import image or GIF") { pickingOverlay = true }
                        ForEach(Array((model.project.overlays ?? []).enumerated()), id: \.element.id) { index, overlay in
                            Button("Edit overlay \(index + 1)") { editingOverlay = overlay }
                        }
                    } label: { VizToolLabel(title: "Overlays", icon: .layers) }
                    .disabled(model.busy).accessibilityIdentifier("timeline.overlays")
                    if selectedOverlay != nil {
                        Button { selectedOverlay = nil } label: { VizToolLabel(title: "Deselect", icon: .done) }
                            .accessibilityLabel("Deselect overlay")
                            .accessibilityIdentifier("overlay.canvas.deselect")
                    }
                    }
                    .labelStyle(ContextToolLabelStyle()).buttonStyle(ContextToolStyle())
                    .environment(\.contextToolWidth, max(60, (toolbarGeometry.size.width - 24) / 4))
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .accessibilityIdentifier("timeline.contextTools")
                .accessibilityHint("Scroll horizontally for more editing tools.")
                }.frame(height: 52)
                if model.exporting {
                    if model.exportInFlight {
                        Text("Exporting…").accessibilityIdentifier("timeline.export.active")
                    }
                    Button("Cancel timeline export") { model.cancelExport() }
                        .accessibilityIdentifier("timeline.export.cancel")
                }
                if let output = model.output { ShareLink("Share timeline export", item: output) }
            } else { Text("Add a video to start a timeline.").foregroundStyle(.secondary) }
            if photosImporting {
                ProgressView("Importing Photos…")
                Button("Cancel Photos import") { photoImportTask?.cancel() }
            } else if model.busy { ProgressView() }
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-Viz60SeekStress") {
                Text(model.seekStressStatus).accessibilityIdentifier("timeline.seekStress")
            }
#endif
        }
        .padding().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(VizWorkspaceStyle.background).tint(VizWorkspaceStyle.accent)
        .preferredColorScheme(.dark)
        .toolbar(.hidden, for: .tabBar)
        .navigationTitle(projectTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let projectID, let entry = try? VizProjectCatalog().read(projectID) { projectTitle = entry.name }
        }
        .toolbar {
            if !model.project.clips.isEmpty {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { Task { await model.undo() } } label: { VizIcon.undo.image.resizable().scaledToFit().frame(width: 20, height: 20) }
                        .disabled(!model.canUndo || model.busy).accessibilityLabel("Undo")
                    Button { Task { await model.redo() } } label: { VizIcon.redo.image.resizable().scaledToFit().frame(width: 20, height: 20) }
                        .disabled(!model.canRedo || model.busy).accessibilityLabel("Redo")
                    Button("Export") { Task { await model.export() } }
                        .disabled(model.busy).accessibilityLabel("Export timeline")
                }
            }
        }
#if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.environment[Viz60Storage.testKey] != nil {
                VStack {
                    Text(model.project.id.uuidString).accessibilityIdentifier("timeline.test.projectID")
                    Text(selectedOverlay?.uuidString ?? "none").accessibilityIdentifier("timeline.test.selectedOverlay")
                }.font(.system(size: 1)).opacity(0.01).allowsHitTesting(false)
            }
        }
#endif
        .onChange(of: selectedOverlay) { _, selection in
            if selection != nil { selectedAudio = nil; model.selected = nil }
        }
        .onChange(of: model.project.audio) { _, clips in
            if let selectedAudio, !clips.contains(where: { $0.id == selectedAudio }) { self.selectedAudio = nil }
        }
        .onChange(of: model.project.overlays ?? []) { _, layers in
            if let selectedOverlay, !layers.contains(where: { $0.id == selectedOverlay }) { self.selectedOverlay = nil }
        }
        #if DEBUG
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-Viz60TimelineFixture") else { return }
            while model.busy && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)) }
            guard !Task.isCancelled, model.project.clips.isEmpty else { return }
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let arguments = ProcessInfo.processInfo.arguments
            var first = (arguments.contains("-Viz60SeekStress") || arguments.contains("-Viz60TouchSeekFixture")) ? "timeline-stress.mp4" : (arguments.contains("-Viz60MixedTimelineFixture") ? "timeline-portrait.mp4" : "timeline-a.mp4")
            if let index = arguments.firstIndex(of: "-Viz60TimelineFirstFixture"), arguments.indices.contains(index + 1) {
                first = arguments[index + 1]
            }
            let fixtures = [first, "timeline-b.mp4", "timeline-audio.wav"].map { docs.appendingPathComponent($0) }
            guard fixtures.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else {
                model.error = "Test fixture is missing; no project was created."
                return
            }
            await model.add(.success(docs.appendingPathComponent(first)), audio: false)
            await model.add(.success(docs.appendingPathComponent("timeline-b.mp4")), audio: false)
            await model.add(.success(docs.appendingPathComponent("timeline-audio.wav")), audio: true)
            if arguments.contains("-Viz60SeekStress") { await model.runSeekStress() }
        }
        #endif
        .onChange(of: photoSelection) { _, items in
            guard !items.isEmpty, !photosImporting else { return }
            photosImporting = true
            photoImportTask = Task {
                defer { photosImporting = false; photoSelection = []; photoImportTask = nil }
                for item in items {
                    guard !Task.isCancelled else { break }
                    do {
                        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                            guard let transfer = try await item.loadTransferable(type: PhotosVideoTransfer.self) else {
                                model.error = "This Photos video is unavailable or unsupported."; break
                            }
                            defer { try? FileManager.default.removeItem(at: transfer.url) }
                            try Task.checkCancellation()
                            await model.add(.success(transfer.url), audio: false)
                        } else {
                            guard let transfer = try await item.loadTransferable(type: PhotosImageTransfer.self) else {
                                model.error = "This Photos image is unavailable or unsupported."; break
                            }
                            defer { try? FileManager.default.removeItem(at: transfer.url) }
                            try Task.checkCancellation()
                            await model.addPhoto(transfer.url)
                        }
                        if model.error != nil { break }
                    } catch is CancellationError { break }
                    catch { model.error = "Could not import this Photos video: \(error.localizedDescription)"; break }
                }
            }
        }
        .onDisappear { photoImportTask?.cancel() }
        .confirmationDialog("Delete overlay?", isPresented: Binding(
            get: { overlayToDelete != nil }, set: { if !$0 { overlayToDelete = nil } }),
            titleVisibility: .visible, presenting: overlayToDelete) { layer in
                Button("Delete overlay", role: .destructive) { Task { await model.removeOverlay(layer.id) } }
                Button("Cancel", role: .cancel) { overlayToDelete = nil }
            } message: { _ in Text("This can be undone.") }
        .confirmationDialog("Delete audio?", isPresented: Binding(
            get: { audioToDelete != nil }, set: { if !$0 { audioToDelete = nil } }),
            titleVisibility: .visible, presenting: audioToDelete) { audio in
                Button("Delete audio", role: .destructive) { Task { await model.deleteAudio(audio.id) } }
                Button("Cancel", role: .cancel) { audioToDelete = nil }
            } message: { _ in Text("This can be undone.") }
        .sheet(item: $editingAudio) { audio in
            AudioMixSheet(duration: audio.duration.time.seconds, mix: audio.mix) { mix in Task { await model.setAudioMix(audio.id, mix: mix) } }
        }
        .sheet(item: $framingClip) { clip in
            ClipFramingSheet(clip: clip, player: model.player, previewState: model.stillPreview,
                             isPlaying: model.isPlaying, canvas: model.project.canvas?.size,
                             preview: { model.previewFraming(clip.id, $0) },
                             cancel: { model.discardFramingDraft(clip.id) },
                             apply: { framing in Task { await model.setFraming(clip.id, framing) } })
        }
        .sheet(item: $precisionTrimClip) { clip in
            PrecisionTrimSheet(clip: clip) { leading, trailing in
                Task { await model.trimPrecisely(clip.id, leading: leading, trailing: trailing) }
            }
        }
        .sheet(item: $speedClip) { clip in
            ClipSpeedSheet(clip: clip) { speed in Task { await model.setSpeed(clip.id, speed) } }
        }
        .sheet(item: $editingSourceAudio) { clip in
            AudioMixSheet(duration: clip.timelineDuration.seconds, mix: clip.sourceAudioMix) { mix in Task { await model.setSourceAudioMix(clip.id, mix: mix) } }
        }
        .sheet(item: $editingOverlay) { overlay in
            VisualOverlaySheet(overlay: overlay, timelineDuration: model.timelineDuration,
                player: model.player, previewState: model.stillPreview, isPlaying: model.isPlaying,
                canvas: model.project.canvas?.size,
                existing: model.project.overlays?.contains(where: { $0.id == overlay.id }) == true,
                canMoveBackward: (model.project.overlays?.firstIndex(where: { $0.id == overlay.id }) ?? 0) > 0,
                canMoveForward: (model.project.overlays?.firstIndex(where: { $0.id == overlay.id }) ?? (model.project.overlays?.count ?? 0)) + 1 < (model.project.overlays?.count ?? 0),
                apply: { value in Task { await model.setOverlay(value) } },
                preview: { model.previewOverlayDraft($0) },
                cancel: { model.discardOverlayDraft() },
                delete: { Task { await model.removeOverlay(overlay.id) } },
                duplicate: { Task { await model.duplicateOverlay(overlay.id) } },
                reorder: { delta in Task { await model.moveOverlay(overlay.id, by: delta) } })
        }
        .sheet(isPresented: $adjusting) {
            if let clip = model.project.clips.first(where: { $0.id == model.selected }) {
                ClipAdjustmentsSheet(clip: clip, sourceURL: model.mediaURL(for: clip), player: model.player, previewState: model.stillPreview,
                    isPlaying: model.isPlaying, canvas: model.project.canvas?.size,
                    preview: { model.previewAdjustments(clip.id, $0) },
                    cancel: { model.discardAdjustmentDraft(clip.id) },
                    apply: { values in Task { await model.setAdjustments(clip.id, values) } })
                    .presentationDetents([.large])
            }
        }
        .sheet(isPresented: $showingFilterPicker) {
            if let clip = model.project.clips.first(where: { $0.id == model.selected }) {
                VizApplyLooksSheet(
                    sourceURL: model.mediaURL(for: clip),
                    sourceTime: clip.originalImage == nil ? clip.start.time : .zero
                ) { adjustments in
                    Task { await model.setAdjustments(clip.id, adjustments) }
                }.presentationDetents([.medium, .large])
            } else {
                Text("Select a clip to apply a filter.").padding()
            }
        }
        .fileImporter(isPresented: $pickingVideo, allowedContentTypes: [.movie]) { result in Task { await model.add(result, audio: false) } }
        .fileImporter(isPresented: $pickingAudio, allowedContentTypes: [.audio]) { result in Task { await model.add(result, audio: true) } }
        .fileImporter(isPresented: $pickingOverlay, allowedContentTypes: [.image]) { result in Task { await model.importOverlay(result) } }
        .alert("Unable to continue", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) { Button("OK") { model.error = nil } } message: { Text(model.error ?? "") }
    }
}

private struct VisualOverlaySheet: View {
    let timelineDuration: Double
    let player: AVPlayer
    @ObservedObject var previewState: TimelineStillPreview
    let isPlaying: Bool
    let canvas: CGSize?
    let existing: Bool
    let canMoveBackward: Bool
    let canMoveForward: Bool
    let apply: (ProjectOverlay) -> Void
    let preview: (ProjectOverlay) -> Void
    let cancel: () -> Void
    let delete: () -> Void
    let duplicate: () -> Void
    let reorder: (Int) -> Void
    @State private var draft: ProjectOverlay
    @State private var start: Double
    @State private var length: Double
    @State private var committed = false
    @FocusState private var editingText: Bool
    @Environment(\.dismiss) private var dismiss
    init(overlay: ProjectOverlay, timelineDuration: Double, player: AVPlayer, previewState: TimelineStillPreview, isPlaying: Bool, canvas: CGSize?, existing: Bool, canMoveBackward: Bool, canMoveForward: Bool, apply: @escaping (ProjectOverlay) -> Void, preview: @escaping (ProjectOverlay) -> Void, cancel: @escaping () -> Void, delete: @escaping () -> Void, duplicate: @escaping () -> Void, reorder: @escaping (Int) -> Void) {
        self.timelineDuration = timelineDuration; self.player = player; self.previewState = previewState; self.isPlaying = isPlaying; self.canvas = canvas
        self.existing = existing; self.canMoveBackward = canMoveBackward; self.canMoveForward = canMoveForward; self.apply = apply; self.preview = preview; self.cancel = cancel; self.delete = delete; self.duplicate = duplicate; self.reorder = reorder
        _draft = State(initialValue: overlay); _start = State(initialValue: overlay.start.time.seconds); _length = State(initialValue: overlay.duration.time.seconds)
    }
    var body: some View {
        NavigationStack {
            Form {
                ZStack {
                    Color.black
                    VideoPlayer(player: player).allowsHitTesting(false)
                    TimelineStillPreviewOverlay(preview: previewState, player: player, isPlaying: isPlaying, showsPlayControl: false)
                        .allowsHitTesting(false)
                }
                .aspectRatio(canvas.map { $0.width / max(1, $0.height) } ?? 1, contentMode: .fit)
                .frame(maxHeight: 160)
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets())
                .accessibilityLabel("Overlay preview at the current playhead")
                .accessibilityIdentifier("overlay.livePreview")
                HStack {
                    Text("Visible")
                    Spacer()
                    Toggle("Visible", isOn: Binding(get: { draft.visible ?? true }, set: { draft.visible = $0 }))
                        .labelsHidden().accessibilityIdentifier("overlay.visible")
                }
                if draft.content == .text {
                    TextField("Text", text: $draft.value, axis: .vertical)
                        .autocorrectionDisabled()
                        .focused($editingText)
                        .lineLimit(1...6).accessibilityIdentifier("overlay.text")
                    Button("Done editing text") { editingText = false }
                        .disabled(!editingText).accessibilityIdentifier("overlay.text.done")
                    Picker("Font", selection: Binding(get: { draft.font ?? "system" }, set: { draft.font = $0 })) {
                        Text("System").tag("system"); Text("Serif").tag("serif"); Text("Monospaced").tag("monospaced")
                    }.accessibilityIdentifier("overlay.font")
                    Picker("Weight", selection: Binding(get: { draft.weight ?? "semibold" }, set: { draft.weight = $0 })) {
                        Text("Regular").tag("regular"); Text("Semibold").tag("semibold"); Text("Bold").tag("bold")
                    }.accessibilityIdentifier("overlay.weight")
                    Picker("Color", selection: Binding(get: { draft.color ?? "white" }, set: { draft.color = $0 })) {
                        Text("White").tag("white"); Text("Black").tag("black"); Text("Red").tag("red"); Text("Yellow").tag("yellow"); Text("Blue").tag("blue")
                    }.accessibilityIdentifier("overlay.color")
                    Picker("Alignment", selection: Binding(get: { draft.alignment ?? "center" }, set: { draft.alignment = $0 })) {
                        Text("Left").tag("left"); Text("Center").tag("center"); Text("Right").tag("right")
                    }.accessibilityIdentifier("overlay.alignment")
                    control("Text size", value: Binding(get: { draft.textScale ?? 1 }, set: { draft.textScale = $0 }), range: 0.5...2)
                }
                control("Horizontal position", value: $draft.x, range: 0...1)
                control("Vertical position", value: $draft.y, range: 0...1)
                control("Width", value: $draft.width, range: 0.05...1)
                control("Rotation", value: $draft.rotation, range: -Double.pi...Double.pi)
                control("Opacity", value: $draft.opacity, range: 0...1)
                control("Start", value: $start, range: 0...max(0.01, timelineDuration - 0.1))
                control("Duration", value: $length, range: 0.1...max(0.1, timelineDuration - start))
                control("Fade in", value: Binding(get: { min(draft.fadeIn ?? 0, length / 2) }, set: { draft.fadeIn = $0 }), range: 0...max(0.01, length / 2))
                control("Fade out", value: Binding(get: { min(draft.fadeOut ?? 0, length / 2) }, set: { draft.fadeOut = $0 }), range: 0...max(0.01, length / 2))
                if existing {
                    Button("Duplicate") { committed = true; duplicate(); dismiss() }
                    Button("Move forward") { committed = true; reorder(1); dismiss() }.disabled(!canMoveForward)
                    Button("Move backward") { committed = true; reorder(-1); dismiss() }.disabled(!canMoveBackward)
                    Button("Delete", role: .destructive) { committed = true; delete(); dismiss() }
                        .accessibilityIdentifier("overlay.delete")
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Overlay")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        draft.start = ProjectTime(CMTime(seconds: start, preferredTimescale: 60000))
                        draft.duration = ProjectTime(CMTime(seconds: min(length, timelineDuration - start), preferredTimescale: 60000))
                        committed = true
                        apply(draft); dismiss()
                    }.disabled(draft.content == .text && draft.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("overlay.apply")
                }
            }
            .onChange(of: start) { _, value in length = min(length, max(0.1, timelineDuration - value)); updatePreview() }
            .onChange(of: length) { _, _ in updatePreview() }
            .onChange(of: draft) { _, _ in updatePreview() }
            .onDisappear { if !committed { cancel() } }
        }
    }
    private func updatePreview() {
        var value = draft
        value.start = ProjectTime(CMTime(seconds: start, preferredTimescale: 60000))
        value.duration = ProjectTime(CMTime(seconds: min(length, timelineDuration - start), preferredTimescale: 60000))
        preview(value)
    }
    private func control(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 12) {
            Text("\(title): \(value.wrappedValue, specifier: "%.2f")")
                .font(.subheadline.monospacedDigit()).lineLimit(3)
                .frame(width: 118, alignment: .leading)
            TimelinePlayheadSlider(position: value.wrappedValue - range.lowerBound, duration: range.upperBound - range.lowerBound,
                                   onSeek: { value.wrappedValue = $0 + range.lowerBound }, onTrackingChanged: { _ in },
                                   identifier: "overlay." + title.replacingOccurrences(of: " ", with: "").lowercased())
                .frame(height: 44)
        }.frame(minHeight: 48)
    }
}

private struct AudioMixSheet: View {
    let duration: Double
    let apply: (AudioClipMix) -> Void
    @State private var draft: AudioClipMix
    @Environment(\.dismiss) private var dismiss
    init(duration: Double, mix: AudioClipMix?, apply: @escaping (AudioClipMix) -> Void) {
        self.duration = duration; self.apply = apply
        var initial = mix ?? AudioClipMix()
        let half = max(0, duration / 2)
        initial.fadeIn = min(initial.fadeIn, half)
        initial.fadeOut = min(initial.fadeOut, half)
        _draft = State(initialValue: initial)
    }
    var body: some View {
        NavigationStack {
            Form {
                Toggle("Mute", isOn: $draft.muted).accessibilityIdentifier("audio.mix.mute")
                VStack(alignment: .leading, spacing: 4) {
                    Text("Volume: \(Int(draft.volume * 100))%")
                    TimelinePlayheadSlider(position: Double(draft.volume), duration: 1,
                                           onSeek: { draft.volume = Float($0) }, onTrackingChanged: { _ in },
                                           identifier: "audio.mix.volume").frame(height: 44)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fade in: \(draft.fadeIn, specifier: "%.1f") s")
                    TimelinePlayheadSlider(position: draft.fadeIn, duration: max(0.01, duration / 2),
                                           onSeek: { draft.fadeIn = $0 }, onTrackingChanged: { _ in },
                                           identifier: "audio.mix.fadeIn").frame(height: 44)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fade out: \(draft.fadeOut, specifier: "%.1f") s")
                    TimelinePlayheadSlider(position: draft.fadeOut, duration: max(0.01, duration / 2),
                                           onSeek: { draft.fadeOut = $0 }, onTrackingChanged: { _ in },
                                           identifier: "audio.mix.fadeOut").frame(height: 44)
                }
            }
            .navigationTitle("Audio")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { apply(draft); dismiss() }.accessibilityIdentifier("audio.mix.apply") }
            }
        }
    }
}

private struct TimelineStillPreviewOverlay: View {
    @ObservedObject var preview: TimelineStillPreview
    let player: AVPlayer
    let isPlaying: Bool
    var showsPlayControl = true
    var body: some View {
        ZStack(alignment: .top) {
            if !isPlaying, let image = preview.image {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fit)
                    .accessibilityLabel("Video preview")
                    .accessibilityValue(preview.submittedTime.map { String(format: "%.3f", $0) } ?? "")
                    .accessibilityIdentifier("timeline.preview.frame")
            }
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-Viz60PreviewTrace") {
                // The test reads this machine-readable counter as an integer;
                // localized Text interpolation can insert grouping separators.
                Text(verbatim: String(preview.inFlightSupersessions)).font(.system(size: 1)).opacity(0.01)
                    .accessibilityIdentifier("timeline.preview.supersessions")
            }
#endif
            if !isPlaying && preview.state == .pending {
                Text("Seeking…").font(.caption).padding(6)
                    .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityIdentifier("timeline.preview.pending")
            }
            if !isPlaying && preview.state == .failed {
                Text("Preview unavailable. Try seeking again.").font(.caption).padding(6)
                    .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityIdentifier("timeline.preview.failed")
            }
        }.allowsHitTesting(false)
            .overlay {
                if showsPlayControl, !isPlaying, preview.image != nil {
                    Button { player.play() } label: { VizIcon.play.image.resizable().scaledToFit().frame(width: 20, height: 20).padding(10).background(.black.opacity(0.75), in: Circle()) }
                        .disabled(preview.state == .pending)
                        .accessibilityLabel("Play")
                        .accessibilityIdentifier("timeline.preview.play")
                }
            }
    }
}


/// Separate 44-point controls remain usable when a clip is narrower than two handles.
private struct PrecisionTrimSheet: View {
    let clip: ProjectClip
    let apply: (Double, Double) -> Void
    @State private var leading = 0.0
    @State private var trailing = 0.0
    @Environment(\.dismiss) private var dismiss
    private var available: Double { max(0, clip.timelineDuration.seconds - 0.1) }
    private var remaining: Double { max(0.1, clip.timelineDuration.seconds - leading - trailing) }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Duration \(remaining, specifier: "%.2f") s")
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .accessibilityIdentifier("clip.precision.duration")
                    Text("Remove time from either edge. Changes are applied together.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Trim edges") {
                    Stepper(value: $leading, in: 0...max(0, available - trailing), step: 0.05) {
                        Text("Start: \(leading, specifier: "%.2f") s")
                    }.accessibilityIdentifier("clip.precision.start")
                    Stepper(value: $trailing, in: 0...max(0, available - leading), step: 0.05) {
                        Text("End: \(trailing, specifier: "%.2f") s")
                    }.accessibilityIdentifier("clip.precision.end")
                }
            }
            .navigationTitle("Precision trim")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { apply(leading, trailing); dismiss() }
                        .disabled(leading + trailing < 0.000001)
                        .accessibilityIdentifier("clip.precision.apply")
                }
            }
        }
    }
}

private struct ClipSpeedSheet: View {
    let sourceDuration: Double
    let apply: (Double) -> Void
    @State private var logarithm: Double
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, apply: @escaping (Double) -> Void) {
        self.apply = apply; self.sourceDuration = clip.duration.time.seconds
        _logarithm = State(initialValue: log10(clip.playbackRate))
    }
    var body: some View {
        NavigationStack {
            Form {
                Text("\(pow(10, logarithm), specifier: "%.2f")×")
                    .font(.title2.monospacedDigit().weight(.semibold))
                Text("Resulting duration: \(sourceDuration / pow(10, logarithm), specifier: "%.2f") s")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityIdentifier("clip.speed.duration")
                Slider(value: $logarithm, in: -1...1)
                    .accessibilityValue(String(format: "%.2f×", pow(10, logarithm)))
                    .accessibilityIdentifier("clip.speed.value")
                Text("Source audio is time-scaled with the clip.").font(.caption)
                Button("Reset speed") { logarithm = 0 }.accessibilityIdentifier("clip.speed.reset")
            }
            .navigationTitle("Clip speed")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { apply(min(10, max(0.1, pow(10, logarithm)))); dismiss() }.accessibilityIdentifier("clip.speed.apply") }
            }
        }
    }
}

private struct ClipFramingSheet: View {
    let clip: ProjectClip
    let player: AVPlayer
    @ObservedObject var previewState: TimelineStillPreview
    let isPlaying: Bool
    let canvas: CGSize?
    let preview: (ClipFraming) -> Void
    let cancel: () -> Void
    let apply: (ClipFraming) -> Void
    @State private var draft: ClipFraming
    @State private var applied = false
    @State private var dragOrigin: CGPoint?
    @State private var zoomOrigin: Double?
    @State private var cropEditing = false
    @State private var cropDraft = CanvasCrop()
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, player: AVPlayer, previewState: TimelineStillPreview, isPlaying: Bool,
         canvas: CGSize?, preview: @escaping (ClipFraming) -> Void, cancel: @escaping () -> Void,
         apply: @escaping (ClipFraming) -> Void) {
        self.clip = clip; self.player = player; self.previewState = previewState; self.isPlaying = isPlaying
        self.canvas = canvas; self.preview = preview; self.cancel = cancel; self.apply = apply
        _draft = State(initialValue: clip.framing ?? ClipFraming())
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    GeometryReader { geometry in
                        ZStack {
                            Color.black
                            VideoPlayer(player: player).allowsHitTesting(false)
                            TimelineStillPreviewOverlay(preview: previewState, player: player, isPlaying: isPlaying, showsPlayControl: false)
                                .allowsHitTesting(false)
                            Rectangle().stroke(.white.opacity(0.35), lineWidth: 1).padding(1).allowsHitTesting(false)
                        }
                        .overlay {
                            if cropEditing {
                                CanvasCropOverlay(crop: $cropDraft)
                            } else {
                            FramingGestureControl(
                                pan: { translation in
                                    if dragOrigin == nil { dragOrigin = CGPoint(x: draft.x, y: draft.y) }
                                    guard let origin = dragOrigin, geometry.size.width > 0, geometry.size.height > 0 else { return }
                                    draft.x = min(1, max(-1, origin.x + translation.width / geometry.size.width))
                                    draft.y = min(1, max(-1, origin.y + translation.height / geometry.size.height))
                                }, panEnd: { dragOrigin = nil }, panCancel: {
                                    if let origin = dragOrigin { draft.x = origin.x; draft.y = origin.y }; dragOrigin = nil
                                },
                                pinch: { scale in
                                    if zoomOrigin == nil { zoomOrigin = draft.zoom }
                                    draft.zoom = min(3, max(1, (zoomOrigin ?? 1) * scale))
                                }, pinchEnd: { zoomOrigin = nil }, pinchCancel: {
                                    if let origin = zoomOrigin { draft.zoom = origin }; zoomOrigin = nil
                                })
                            }
                        }
                    }
                    .aspectRatio(canvas.map { $0.width / max(1, $0.height) } ?? 1, contentMode: .fit)
                    .frame(maxHeight: 240)
                if !cropEditing {
                Picker("Canvas fit", selection: $draft.fill) {
                    Text("Fit").tag(false); Text("Fill").tag(true)
                }.pickerStyle(.segmented).accessibilityIdentifier("clip.frame.mode")
                control("Zoom", value: $draft.zoom, range: 1...3, id: "clip.frame.zoom")
                control("Horizontal position", value: $draft.x, range: -1...1, id: "clip.frame.x")
                control("Vertical position", value: $draft.y, range: -1...1, id: "clip.frame.y")
                Button("Edit crop rectangle") {
                    cropDraft = draft.crop ?? CanvasCrop()
                    var uncropped = draft; uncropped.crop = nil
                    preview(uncropped)
                    cropEditing = true
                }.frame(maxWidth: .infinity, minHeight: 44).disabled(cropEditing)
                    .accessibilityIdentifier("clip.frame.crop")
                Button("Rotate 90°") {
                    let turns = ((draft.rotationQuarterTurns ?? 0) + 1) % 4
                    draft.rotationQuarterTurns = turns == 0 ? nil : turns
                }.frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityValue("\((draft.rotationQuarterTurns ?? 0) * 90) degrees")
                    .accessibilityIdentifier("clip.frame.rotate")
                Button("Reset framing") { draft = ClipFraming() }.accessibilityIdentifier("clip.frame.reset")
                    .frame(maxWidth: .infinity, minHeight: 44)
                } else {
                    control("Crop left", value: Binding(get: { cropDraft.x }, set: { cropDraft.x = min($0, max(0, 1 - cropDraft.width)) }), range: 0...max(0.001, 1 - cropDraft.width), id: "clip.crop.x")
                    control("Crop top", value: Binding(get: { cropDraft.y }, set: { cropDraft.y = min($0, max(0, 1 - cropDraft.height)) }), range: 0...max(0.001, 1 - cropDraft.height), id: "clip.crop.y")
                    control("Crop width", value: Binding(get: { cropDraft.width }, set: { cropDraft.width = min($0, 1 - cropDraft.x) }), range: 0.1...max(0.100001, 1 - cropDraft.x), id: "clip.crop.width")
                    control("Crop height", value: Binding(get: { cropDraft.height }, set: { cropDraft.height = min($0, 1 - cropDraft.y) }), range: 0.1...max(0.100001, 1 - cropDraft.y), id: "clip.crop.height")
                }
                }.padding()
            }
            .background(VizWorkspaceStyle.background)
            .navigationTitle("Frame clip")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(cropEditing ? "Cancel crop" : "Cancel") {
                        if cropEditing { cropEditing = false; preview(draft) } else { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if cropEditing {
                        Button("Done crop") {
                            draft.crop = cropDraft == CanvasCrop() ? nil : cropDraft
                            cropEditing = false
                            preview(draft)
                        }.accessibilityIdentifier("clip.frame.crop.done")
                    } else {
                        Button("Apply") { applied = true; apply(draft); dismiss() }.accessibilityIdentifier("clip.frame.apply")
                    }
                }
            }
        }
        .onChange(of: draft) { _, value in preview(value) }
        .onDisappear { if !applied { cancel() } }
    }
    private func control(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, id: String) -> some View {
        VStack(alignment: .leading) {
            Text("\(title): \(value.wrappedValue, specifier: "%.2f")")
            Slider(value: value, in: range).accessibilityIdentifier(id)
        }
    }
}

/// Rectangle coordinates are normalized to the project canvas, not the source file.
private struct CanvasCropOverlay: View {
    @Binding var crop: CanvasCrop
    @State private var start: CanvasCrop?
    @GestureState private var dragActive = false
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let x = crop.x * size.width, y = crop.y * size.height
            let width = crop.width * size.width, height = crop.height * size.height
            ZStack(alignment: .topLeading) {
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .frame(width: width, height: height)
                    .overlay { Rectangle().stroke(VizWorkspaceStyle.accent, lineWidth: 2) }
                    .position(x: x + width / 2, y: y + height / 2)
                    .gesture(drag(size: size, edge: 0))
                    .accessibilityLabel("Move crop rectangle")
                    .accessibilityValue(String(format: "%.3f,%.3f,%.3f,%.3f", crop.x, crop.y, crop.width, crop.height))
                    .accessibilityIdentifier("clip.crop.move")
                handle(size: size, x: x, y: y, edge: 1, label: "Crop top left")
                handle(size: size, x: x + width, y: y + height, edge: 2, label: "Crop bottom right")
            }
        }.onChange(of: dragActive) { _, active in
            if !active, let initial = start { crop = initial; start = nil }
        }
    }
    private func handle(size: CGSize, x: CGFloat, y: CGFloat, edge: Int, label: String) -> some View {
        let centerX = min(max(22, x), max(22, size.width - 22))
        let centerY = min(max(22, y), max(22, size.height - 22))
        return Circle().fill(VizWorkspaceStyle.accent).frame(width: 12, height: 12)
            .offset(x: x - centerX, y: y - centerY)
            .frame(width: 44, height: 44).contentShape(Rectangle())
            .position(x: centerX, y: centerY)
            .highPriorityGesture(drag(size: size, edge: edge))
            .accessibilityLabel(label)
            .accessibilityIdentifier(edge == 1 ? "clip.crop.topLeft" : "clip.crop.bottomRight")
    }
    private func drag(size: CGSize, edge: Int) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .updating($dragActive) { _, active, _ in active = true }
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                if start == nil { start = crop }
                guard let initial = start else { return }
                let dx = Double(value.translation.width / size.width), dy = Double(value.translation.height / size.height)
                if edge == 0 {
                    crop.x = min(max(0, initial.x + dx), 1 - initial.width)
                    crop.y = min(max(0, initial.y + dy), 1 - initial.height)
                } else if edge == 1 {
                    let right = initial.x + initial.width, bottom = initial.y + initial.height
                    crop.x = min(max(0, initial.x + dx), right - 0.1)
                    crop.y = min(max(0, initial.y + dy), bottom - 0.1)
                    crop.width = right - crop.x; crop.height = bottom - crop.y
                } else {
                    crop.width = min(max(0.1, initial.width + dx), 1 - initial.x)
                    crop.height = min(max(0.1, initial.height + dy), 1 - initial.y)
                }
            }
            .onEnded { _ in start = nil }
    }
}

/// The visible preview has a native hit target; sliders remain the accessible
/// alternative for precise position and zoom adjustments.
private struct FramingGestureControl: UIViewRepresentable {
    let pan: (CGSize) -> Void
    let panEnd: () -> Void
    let panCancel: () -> Void
    let pinch: (CGFloat) -> Void
    let pinchEnd: () -> Void
    let pinchCancel: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .custom)
        button.backgroundColor = .clear
        button.accessibilityLabel = "Framing preview. Drag to position or pinch to zoom."
        button.accessibilityIdentifier = "clip.frame.preview"
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:)))
        pan.delegate = context.coordinator; pinch.delegate = context.coordinator
        button.addGestureRecognizer(pan); button.addGestureRecognizer(pinch)
        return button
    }
    func updateUIView(_ view: UIButton, context: Context) { context.coordinator.parent = self }
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: FramingGestureControl
        init(_ parent: FramingGestureControl) { self.parent = parent }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
        @objc func pan(_ recognizer: UIPanGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed:
                let value = recognizer.translation(in: recognizer.view)
                parent.pan(CGSize(width: value.x, height: value.y))
            case .ended: parent.panEnd()
            case .cancelled, .failed: parent.panCancel()
            default: break
            }
        }
        @objc func pinch(_ recognizer: UIPinchGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed: parent.pinch(recognizer.scale)
            case .ended: parent.pinchEnd()
            case .cancelled, .failed: parent.pinchCancel()
            default: break
            }
        }
    }
}

private struct ClipLook: Identifiable {
    let id: String
    let title: String
    let adjustments: ClipAdjustments
    static let all: [ClipLook] = [
        ClipLook(id: "original", title: "Original", adjustments: ClipAdjustments()),
        ClipLook(id: "mono", title: "Mono", adjustments: ClipAdjustments(enabled: true, brightness: 0, contrast: 1, saturation: 0)),
        ClipLook(id: "vivid", title: "Vivid", adjustments: ClipAdjustments(enabled: true, brightness: 0, contrast: 1.1, saturation: 1.35)),
        ClipLook(id: "soft", title: "Soft", adjustments: ClipAdjustments(enabled: true, brightness: 0.04, contrast: 0.9, saturation: 0.9))
    ]
}

private struct ClipAdjustmentsSheet: View {
    let clip: ProjectClip
    let sourceURL: URL
    let player: AVPlayer
    @ObservedObject var previewState: TimelineStillPreview
    let isPlaying: Bool
    let canvas: CGSize?
    let preview: (ClipAdjustments) -> Void
    let cancel: () -> Void
    let apply: (ClipAdjustments) -> Void
    @State private var draft: ClipAdjustments
    @State private var applied = false
    @State private var comparing = false
    @State private var browsingLooks = false
    @State private var thumbnails: [String: UIImage] = [:]
    @State private var thumbnailFailed = false
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, sourceURL: URL, player: AVPlayer, previewState: TimelineStillPreview, isPlaying: Bool, canvas: CGSize?, preview: @escaping (ClipAdjustments) -> Void, cancel: @escaping () -> Void, apply: @escaping (ClipAdjustments) -> Void) {
        self.clip = clip; self.sourceURL = sourceURL; self.player = player; self.previewState = previewState; self.isPlaying = isPlaying; self.canvas = canvas
        self.preview = preview; self.cancel = cancel; self.apply = apply
        _draft = State(initialValue: clip.adjustments ?? ClipAdjustments())
    }
    var body: some View {
        NavigationStack {
            Form {
                ZStack {
                    Color.black
                    VideoPlayer(player: player).allowsHitTesting(false)
                    TimelineStillPreviewOverlay(preview: previewState, player: player, isPlaying: isPlaying, showsPlayControl: false)
                        .allowsHitTesting(false)
                }
                .aspectRatio(canvas.map { $0.width / max(1, $0.height) } ?? 1, contentMode: .fit)
                .frame(maxHeight: 200)
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets())
                .accessibilityLabel("Adjustment preview")
                Picker("Editing mode", selection: $browsingLooks) {
                    Text("Adjust").tag(false)
                    Text("Looks").tag(true)
                }.pickerStyle(.segmented).accessibilityIdentifier("clip.look.mode")
                if browsingLooks {
                Section("Looks") {
                    if thumbnailFailed {
                        Text("Preview thumbnails unavailable").font(.caption).foregroundStyle(.secondary)
                    }
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(spacing: 12) {
                            ForEach(ClipLook.all) { look in
                                Button {
                                    let wasComparing = comparing
                                    let unchanged = draft == look.adjustments
                                    comparing = false
                                    draft = look.adjustments
                                    // An unchanged selection does not trigger onChange,
                                    // so explicitly restore its edited preview.
                                    if wasComparing && unchanged { preview(draft) }
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 8).fill(VizWorkspaceStyle.surface)
                                            if let image = thumbnails[look.id] {
                                                Image(uiImage: image).resizable().scaledToFill().frame(width: 72, height: 72).clipped()
                                                    .accessibilityLabel("\(look.title) preview")
                                                    .accessibilityIdentifier("clip.look.preview.\(look.id)")
                                            } else if !thumbnailFailed { ProgressView() }
                                        }.frame(width: 72, height: 72).clipShape(RoundedRectangle(cornerRadius: 8))
                                            .overlay { RoundedRectangle(cornerRadius: 8).stroke(draft == look.adjustments ? VizWorkspaceStyle.accent : .clear, lineWidth: 2) }
                                        Text(look.title).font(.caption)
                                    }
                                }.buttonStyle(.borderless)
                                    .accessibilityValue(draft == look.adjustments ? "Selected" : "Not selected")
                                    .accessibilityIdentifier("clip.look.\(look.id)")
                            }
                        }.padding(.vertical, 4)
                    }.accessibilityLabel("Clip looks")
                }
                }
                HStack {
                    Button("Reset") { draft = ClipAdjustments() }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("clip.effect.reset")
                    Spacer()
                    Button(comparing ? "Show edit" : "Compare") {
                        comparing.toggle()
                        preview(comparing ? ClipAdjustments() : draft)
                    }.buttonStyle(.borderless).accessibilityIdentifier("clip.effect.compare")
                }
                if !browsingLooks {
                HStack {
                    Text("Enable adjustments")
                    Spacer()
                    Toggle("Enable adjustments", isOn: $draft.enabled).labelsHidden()
                        .accessibilityIdentifier("clip.effect.enabled")
                }
                adjustment("Brightness", value: $draft.brightness, range: -0.5...0.5, id: "clip.effect.brightness")
                adjustment("Contrast", value: $draft.contrast, range: 0.5...1.5, id: "clip.effect.contrast")
                adjustment("Saturation", value: $draft.saturation, range: 0...2, id: "clip.effect.saturation")
                }
            }
            .navigationTitle("Adjust clip")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { applied = true; apply(draft); dismiss() }.accessibilityIdentifier("clip.effect.apply") }
            }
        }
        .task(id: browsingLooks) {
            guard browsingLooks, thumbnails.isEmpty, !thumbnailFailed else { return }
            let url = sourceURL
            let time = clip.originalImage == nil ? clip.start.time : CMTime.zero
            let worker = Task.detached(priority: .utility) { () -> [String: UIImage]? in
                do {
                    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                    generator.appliesPreferredTrackTransform = true
                    generator.maximumSize = CGSize(width: 144, height: 144)
                    let cg = try await withTaskCancellationHandler {
                        try await generator.image(at: time).image
                    } onCancel: { generator.cancelAllCGImageGeneration() }
                    guard !Task.isCancelled else { return nil }
                    guard let device = MTLCreateSystemDefaultDevice() else { return nil }
                    let context = try MTIContext(device: device)
                    let source = MTIImage(cgImage: cg, isOpaque: true)
                    var images: [String: UIImage] = [:]
                    for look in ClipLook.all {
                        guard !Task.isCancelled else { return nil }
                        let value = look.adjustments
                        let settings = value.enabled ? VideoEffectSettings(brightness: value.brightness, contrast: value.contrast, saturation: value.saturation) : VideoEffectSettings(brightness: 0, contrast: 1, saturation: 1)
                        images[look.id] = UIImage(cgImage: try context.makeCGImage(from: settings.applying(to: source)))
                    }
                    return images
                } catch { return nil }
            }
            let result = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { return }
            if let result { thumbnails = result } else { thumbnailFailed = true }
        }
        .onChange(of: draft) { _, value in if !comparing { preview(value) } }
        .onDisappear { if !applied { cancel() } }
    }
    private func adjustment(_ title: String, value: Binding<Float>, range: ClosedRange<Float>, id: String) -> some View {
        VStack(alignment: .leading) {
            Text("\(title): \(value.wrappedValue, specifier: "%.2f")")
            Slider(value: value, in: range).accessibilityIdentifier(id)
        }
    }
}
