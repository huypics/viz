import SwiftUI
import AVKit
import UniformTypeIdentifiers

struct TimelineEditorView: View {
    @StateObject private var model = TimelineEditorModel()
    @State private var pickingVideo = false
    @State private var pickingAudio = false
    var body: some View {
        VStack(spacing: 12) {
            if !model.project.clips.isEmpty {
                VideoPlayer(player: model.player).frame(maxHeight: 280).clipShape(RoundedRectangle(cornerRadius: 12))
                Text("Video clips").frame(maxWidth: .infinity, alignment: .leading).font(.headline)
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Array(model.project.clips.enumerated()), id: \.element.id) { index, clip in
                            Button { model.selected = clip.id } label: {
                                VStack { Text("Clip \(index + 1)"); Text("\(clip.duration.time.seconds, specifier: "%.1f") s").font(.caption) }
                                    .frame(width: max(90, min(180, clip.duration.time.seconds * 25)), height: 70)
                                    .background(model.selected == clip.id ? Color.mint.opacity(0.35) : Color.gray.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain).accessibilityIdentifier("timeline.clip.\(clip.id.uuidString)")
                        }
                    }
                }.frame(height: 80)
                ForEach(model.project.audio) { audio in
                    Text("Audio · starts \(audio.timelineStart.time.seconds, specifier: "%.1f") s · \(audio.duration.time.seconds, specifier: "%.1f") s")
                        .frame(maxWidth: .infinity, alignment: .leading).padding(8).background(.purple.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
                }
                HStack {
                    Button("Move earlier") { if let id = model.selected { Task { await model.move(id, by: -1) } } }.disabled(!model.canMoveEarlier || model.busy)
                    Button("Move later") { if let id = model.selected { Task { await model.move(id, by: 1) } } }.disabled(!model.canMoveLater || model.busy)
                    Button("Undo") { Task { await model.undo() } }.disabled(!model.canUndo || model.busy)
                    Button("Redo") { Task { await model.redo() } }.disabled(!model.canRedo || model.busy)
                }.font(.caption)
                Button("Export timeline") { Task { await model.export() } }.disabled(model.busy)
                if let output = model.output { ShareLink("Share timeline export", item: output) }
            } else { Text("Add a video to start a timeline.").foregroundStyle(.secondary) }
            HStack {
                Button("Add video") { pickingVideo = true }.disabled(model.busy)
                Button("Add audio") { pickingAudio = true }.disabled(model.busy || model.project.clips.isEmpty)
            }
            if model.busy { ProgressView() }
        }
        .padding().frame(maxWidth: .infinity, maxHeight: .infinity).background(.black)
        .navigationTitle("Timeline")
        #if DEBUG
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-Viz60TimelineFixture") else { return }
            while model.busy && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)) }
            guard !Task.isCancelled, model.project.clips.isEmpty else { return }
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            await model.add(.success(docs.appendingPathComponent("timeline-a.mp4")), audio: false)
            await model.add(.success(docs.appendingPathComponent("timeline-b.mp4")), audio: false)
            await model.add(.success(docs.appendingPathComponent("timeline-audio.wav")), audio: true)
        }
        #endif
        .fileImporter(isPresented: $pickingVideo, allowedContentTypes: [.movie]) { result in Task { await model.add(result, audio: false) } }
        .fileImporter(isPresented: $pickingAudio, allowedContentTypes: [.audio]) { result in Task { await model.add(result, audio: true) } }
        .alert("Unable to continue", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) { Button("OK") { model.error = nil } } message: { Text(model.error ?? "") }
    }
}
