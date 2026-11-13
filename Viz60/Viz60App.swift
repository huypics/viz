import SwiftUI
import AVKit
import UniformTypeIdentifiers

@main
struct Viz60App: App {
    var body: some Scene {
        WindowGroup {
            if Viz60Storage.invalidTestConfiguration {
                Text("Invalid test configuration. No project was opened.")
                    .accessibilityIdentifier("test.isolation.invalid")
            } else { SliceView().preferredColorScheme(.dark) }
        }
    }
}

struct SliceView: View {
    @StateObject private var editor = SliceEditor()
    @State private var importing = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if editor.player.currentItem != nil {
                    VideoPlayer(player: editor.player)
                        .aspectRatio(editor.aspectRatio, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .accessibilityIdentifier("preview")
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Trim").font(.headline)
                        HStack {
                            Text("Start \(editor.start.seconds, specifier: "%.1f")s")
                            Slider(value: $editor.startSeconds, in: 0...max(0.01, editor.duration.seconds - 0.1))
                                .accessibilityIdentifier("trim.start")
                        }
                        HStack {
                            Text("End \(editor.end.seconds, specifier: "%.1f")s")
                            Slider(value: $editor.endSeconds, in: 0.1...max(0.1, editor.duration.seconds))
                                .accessibilityIdentifier("trim.end")
                        }
                    }.padding().background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16)).disabled(editor.exporting || editor.importing)
                    HStack {
                        Text("Color treatment")
                        Spacer()
                        Toggle("Color treatment", isOn: $editor.effectEnabled).labelsHidden()
                            .disabled(editor.exporting || editor.importing)
                            .accessibilityIdentifier("video.effect")
                    }
                    Button("Export video") { Task { await editor.export() } }
                        .buttonStyle(.borderedProminent).tint(.mint)
                        .disabled(editor.exporting || editor.importing)
                        .accessibilityIdentifier("export")
                    if editor.exporting {
                        ProgressView("Exporting…").accessibilityIdentifier("export.progress")
                        Button("Cancel export") { editor.cancelExport() }.accessibilityIdentifier("export.cancel")
                    }
                    if let output = editor.output { ShareLink("Share export", item: output) }
                    #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-Viz60ControlledCancel") {
                        Text(editor.controlledExportStatus).accessibilityIdentifier("export.test.status")
                    }
                    #endif
                } else {
                    Spacer()
                    Image(systemName: "film.stack").font(.system(size: 45)).foregroundStyle(.mint)
                    Text("Start with a video").font(.title2.bold())
                    Text("Choose a video from Files to preview and trim.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Spacer()
                }
                NavigationLink("Open timeline editor") { TimelineEditorView() }.disabled(editor.exporting || editor.importing)
                #if DEBUG
                Button("Choose video") { importing = true }.buttonStyle(.bordered).disabled(editor.exporting || editor.importing).accessibilityIdentifier("import").accessibilityValue(editor.mediaIdentifier + "|" + editor.importTrace)
                #else
                Button("Choose video") { importing = true }.buttonStyle(.bordered).disabled(editor.exporting || editor.importing).accessibilityIdentifier("import")
                #endif
            }
            .padding().frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black).navigationTitle("Viz").navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            .task {
                if ProcessInfo.processInfo.arguments.contains("-Viz60GPUCompositorProbe") {
                    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    await GPUCompositorProbe.run(url: docs.appendingPathComponent("fixture.mp4"), report: docs.appendingPathComponent("gpu-compositor.txt"))
                }
                if ProcessInfo.processInfo.arguments.contains("-Viz60GPUDiagnostics") {
                    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    await GPUDiagnostics.run(url: docs.appendingPathComponent("fixture.mp4"), report: docs.appendingPathComponent("gpu-diagnostics.txt"))
                }
                guard ProcessInfo.processInfo.arguments.contains("-Viz60Smoke") || ProcessInfo.processInfo.arguments.contains("-Viz60Fixture") else { return }
                let arguments = ProcessInfo.processInfo.arguments
                let fixtureName: String
                if let index = arguments.firstIndex(of: "-Viz60FixtureName"), arguments.indices.contains(index + 1) {
                    fixtureName = arguments[index + 1]
                } else { fixtureName = "fixture.mp4" }
                let fixture = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fixtureName)
                await editor.importVideo(.success(fixture))
                guard ProcessInfo.processInfo.arguments.contains("-Viz60Smoke"), editor.duration.seconds > 2 else { return }
                if ProcessInfo.processInfo.arguments.contains("-Viz60FilterSmoke") { editor.effectEnabled = true }
                editor.startSeconds = 0.5
                editor.endSeconds = 1.5
                await editor.export()
                if let output = editor.output {
                    let report = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("smoke-output.mp4")
                    try? FileManager.default.removeItem(at: report)
                    try? FileManager.default.copyItem(at: output, to: report)
                }
            }
            #endif
            .fileImporter(isPresented: $importing, allowedContentTypes: [.movie]) { result in
                Task { await editor.importVideo(result) }
            }
            .alert("Unable to continue", isPresented: Binding(get: { editor.error != nil }, set: { if !$0 { editor.error = nil } })) {
                Button("OK") { editor.error = nil }
            } message: { Text(editor.error ?? "") }
        }
    }
}
