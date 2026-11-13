import SwiftUI
import AVKit
import UniformTypeIdentifiers
import PhotosUI

struct TimelineEditorView: View {
    @StateObject private var model = TimelineEditorModel()
    @State private var pickingVideo = false
    @State private var pickingAudio = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var photosImporting = false
    @State private var photoImportTask: Task<Void, Never>?
    @State private var pointsPerSecond = 40.0
    @State private var adjusting = false
    @State private var editingAudio: ProjectAudio?
    var body: some View {
        VStack(spacing: 12) {
            if !model.project.clips.isEmpty {
                VideoPlayer(player: model.player).frame(maxHeight: 280).clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay { TimelineStillPreviewOverlay(preview: model.stillPreview, player: model.player, isPlaying: model.isPlaying) }
                    .overlay(alignment: .bottom) {
                        if model.seekFailed {
                            Text("Unable to seek. Try again.").font(.caption).padding(6)
                                .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                                .accessibilityIdentifier("timeline.seek.failed")
                                .allowsHitTesting(false)
                        }
                    }
                HStack {
                    Text("\(model.playhead, specifier: "%.1f") s").font(.caption.monospacedDigit()).frame(width: 72, alignment: .leading).accessibilityIdentifier("timeline.time")
                    TimelinePlayheadSlider(position: model.playhead, duration: model.timelineDuration,
                                           onSeek: model.seek, onTrackingChanged: model.setScrubbing)
                        .frame(height: 44)
                }
                Text("Video clips").frame(maxWidth: .infinity, alignment: .leading).font(.headline)
                HStack {
                    Text("Zoom").font(.caption)
                    Slider(value: $pointsPerSecond, in: 25...100).accessibilityIdentifier("timeline.zoom")
                    Menu("Canvas") {
                        Button("9:16") { Task { await model.setCanvasAspect(width: 9, height: 16) } }
                        Button("16:9") { Task { await model.setCanvasAspect(width: 16, height: 9) } }
                        Button("1:1") { Task { await model.setCanvasAspect(width: 1, height: 1) } }
                    }.disabled(model.busy).accessibilityIdentifier("timeline.canvas")
                }
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 0) {
                            ForEach(Array(model.project.clips.enumerated()), id: \.element.id) { index, clip in
                                TimelineClipView(clip: clip, sourceURL: model.mediaURL(for: clip), index: index,
                                    width: max(1, clip.duration.time.seconds * pointsPerSecond),
                                    selected: model.selected == clip.id,
                                    select: { model.selected = clip.id },
                                    reorder: { id in Task { await model.reorder(id, before: clip.id) } },
                                    trim: { start, delta in await model.trim(clip.id, startEdge: start, delta: delta) })
                            }
                        }
                        ForEach(model.project.audio) { audio in
                            HStack(spacing: 0) {
                                Color.clear.frame(width: max(0, audio.timelineStart.time.seconds * pointsPerSecond))
                                TimelineAudioView(audio: audio, pointsPerSecond: pointsPerSecond, move: { delta in await model.moveAudio(audio.id, delta: delta) }, trim: { start, delta in await model.trimAudio(audio.id, startEdge: start, delta: delta) })
                            }
                        }
                    }
                }.frame(height: model.project.audio.isEmpty ? 80 : 125)
                HStack {
                    Button("Move earlier") { if let id = model.selected { Task { await model.move(id, by: -1) } } }.disabled(!model.canMoveEarlier || model.busy)
                    Button("Move later") { if let id = model.selected { Task { await model.move(id, by: 1) } } }.disabled(!model.canMoveLater || model.busy)
                    Button("Split") { Task { await model.splitSelected() } }.disabled(!model.canSplit || model.busy)
                    Button("Delete") { Task { await model.deleteSelected() } }.disabled(model.selected == nil || model.project.clips.count < 2 || model.busy)
                    Button("Undo") { Task { await model.undo() } }.disabled(!model.canUndo || model.busy)
                    Button("Redo") { Task { await model.redo() } }.disabled(!model.canRedo || model.busy)
                }.font(.caption)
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
                HStack {
                    Button("Adjust selected clip") { model.focusSelectedClip(); adjusting = true }
                        .disabled(model.selected == nil || model.busy)
                        .accessibilityIdentifier("timeline.adjust")
                    if !model.project.audio.isEmpty {
                        Menu("Audio controls") {
                            ForEach(Array(model.project.audio.enumerated()), id: \.element.id) { index, audio in
                                Button("Audio \(index + 1)") { editingAudio = audio }
                            }
                        }.disabled(model.busy).accessibilityIdentifier("timeline.audioControls")
                    }
                }
                Button("Export timeline") { Task { await model.export() } }.disabled(model.busy)
                if model.exporting {
                    if model.exportInFlight {
                        Text("Exporting…").accessibilityIdentifier("timeline.export.active")
                    }
                    Button("Cancel timeline export") { model.cancelExport() }
                        .accessibilityIdentifier("timeline.export.cancel")
                }
                if let output = model.output { ShareLink("Share timeline export", item: output) }
            } else { Text("Add a video to start a timeline.").foregroundStyle(.secondary) }
            HStack {
                Button("Add video") { pickingVideo = true }.disabled(model.busy || photosImporting)
                PhotosPicker(selection: $photoSelection, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .any(of: [.videos, .images])) {
                    Text("Photos & videos")
                }.disabled(model.busy || photosImporting).accessibilityIdentifier("timeline.photos")
                Button("Add audio") { pickingAudio = true }.disabled(model.busy || photosImporting || model.project.clips.isEmpty)
            }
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
        .padding().frame(maxWidth: .infinity, maxHeight: .infinity).background(.black)
        .navigationTitle("Timeline")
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
        .sheet(item: $editingAudio) { audio in
            AudioMixSheet(audio: audio) { mix in Task { await model.setAudioMix(audio.id, mix: mix) } }
        }
        .sheet(isPresented: $adjusting) {
            if let clip = model.project.clips.first(where: { $0.id == model.selected }) {
                ClipAdjustmentsSheet(clip: clip,
                    preview: { model.previewAdjustments(clip.id, $0) },
                    cancel: { model.discardAdjustmentDraft(clip.id) },
                    apply: { values in Task { await model.setAdjustments(clip.id, values) } })
                    .presentationDetents([.medium, .large])
            }
        }
        .fileImporter(isPresented: $pickingVideo, allowedContentTypes: [.movie]) { result in Task { await model.add(result, audio: false) } }
        .fileImporter(isPresented: $pickingAudio, allowedContentTypes: [.audio]) { result in Task { await model.add(result, audio: true) } }
        .alert("Unable to continue", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) { Button("OK") { model.error = nil } } message: { Text(model.error ?? "") }
    }
}

private struct AudioMixSheet: View {
    let audio: ProjectAudio
    let apply: (AudioClipMix) -> Void
    @State private var draft: AudioClipMix
    @Environment(\.dismiss) private var dismiss
    init(audio: ProjectAudio, apply: @escaping (AudioClipMix) -> Void) {
        self.audio = audio; self.apply = apply
        var initial = audio.mix ?? AudioClipMix()
        let half = max(0, audio.duration.time.seconds / 2)
        initial.fadeIn = min(initial.fadeIn, half)
        initial.fadeOut = min(initial.fadeOut, half)
        _draft = State(initialValue: initial)
    }
    var body: some View {
        NavigationStack {
            Form {
                Toggle("Mute", isOn: $draft.muted).accessibilityIdentifier("audio.mix.mute")
                Text("Volume: \(Int(draft.volume * 100))%")
                Slider(value: $draft.volume, in: 0...1).accessibilityIdentifier("audio.mix.volume")
                Text("Fade in: \(draft.fadeIn, specifier: "%.1f") s")
                Slider(value: $draft.fadeIn, in: 0...max(0.01, audio.duration.time.seconds / 2)).accessibilityIdentifier("audio.mix.fadeIn")
                Text("Fade out: \(draft.fadeOut, specifier: "%.1f") s")
                Slider(value: $draft.fadeOut, in: 0...max(0.01, audio.duration.time.seconds / 2)).accessibilityIdentifier("audio.mix.fadeOut")
            }
            .navigationTitle("Audio")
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
                Text("\(preview.inFlightSupersessions)").font(.system(size: 1)).opacity(0.01)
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
            .overlay(alignment: .bottom) {
                if !isPlaying, preview.image != nil {
                    Button { player.play() } label: { Image(systemName: "play.fill").padding(10).background(.black.opacity(0.75), in: Circle()) }
                        .disabled(preview.state == .pending)
                        .accessibilityLabel("Play")
                        .accessibilityIdentifier("timeline.preview.play")
                }
            }
    }
}


private struct ClipAdjustmentsSheet: View {
    let clip: ProjectClip
    let preview: (ClipAdjustments) -> Void
    let cancel: () -> Void
    let apply: (ClipAdjustments) -> Void
    @State private var draft: ClipAdjustments
    @State private var applied = false
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, preview: @escaping (ClipAdjustments) -> Void, cancel: @escaping () -> Void, apply: @escaping (ClipAdjustments) -> Void) {
        self.clip = clip; self.preview = preview; self.cancel = cancel; self.apply = apply
        _draft = State(initialValue: clip.adjustments ?? ClipAdjustments())
    }
    var body: some View {
        NavigationStack {
            Form {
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
            .navigationTitle("Adjust clip")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { applied = true; apply(draft); dismiss() }.accessibilityIdentifier("clip.effect.apply") }
            }
        }
        .onChange(of: draft) { _, value in preview(value) }
        .onDisappear { if !applied { cancel() } }
    }
    private func adjustment(_ title: String, value: Binding<Float>, range: ClosedRange<Float>, id: String) -> some View {
        VStack(alignment: .leading) {
            Text("\(title): \(value.wrappedValue, specifier: "%.2f")")
            Slider(value: value, in: range).accessibilityIdentifier(id)
        }
    }
}
