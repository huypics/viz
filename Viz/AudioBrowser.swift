import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

private struct BuiltInAudio: Identifiable {
    let id: String
    let title: String
    let kind: AudioLayer.Kind
    var filename: String { (kind == .music ? "music_" : "sfx_") + id }
}

struct AudioBrowser: View {
    @Bindable var model: EditorModel
    let clipID: UUID?
    let selectedLayerID: UUID?
    @State private var showCatalog = false
    @State private var selection: AudioLayer.Kind = .music
    @State private var preview: AVAudioPlayer?
    @State private var playingName: String?
    @State private var importing = false
    @State private var searchQuery = ""
    @AppStorage("VizRecentAudioIDs") private var recentAudioIDs = ""
    @Environment(\.dismiss) private var dismiss

    private let music = ["chill", "travel", "cinematic", "happy", "ambient"]
    private let sounds = ["pop", "click", "whoosh", "swipe", "camera", "notification", "ding", "sparkle", "impact", "transition", "beep", "chime", "bubble", "tick", "rise", "drop", "pulse", "tada", "soft_hit", "twinkle"]

    init(model: EditorModel, clipID: UUID? = nil, selectedLayerID: UUID? = nil) {
        self.model = model
        self.clipID = clipID
        self.selectedLayerID = selectedLayerID
        #if DEBUG
        if ProcessInfo.processInfo.arguments.last == "sound" { _selection = State(initialValue: .sound) }
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let selectedLayerID, model.project.audioLayers.contains(where: { $0.id == selectedLayerID }), !showCatalog {
                        HStack {
                            Button { model.togglePlay() } label: {
                                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill").frame(width: 44, height: 44)
                            }.accessibilityLabel(model.isPlaying ? "Pause" : "Play")
                            Text("\(Int(model.playhead / 60)):\(String(format: "%02d", Int(model.playhead) % 60))")
                                .font(VizTypography.timecode).monospacedDigit()
                            Spacer()
                        }
                        AudioLayerControls(model: model, layerID: selectedLayerID, initiallyExpanded: true)
                        Button("Music and Sound") { showCatalog = true }.frame(minHeight: 44)
                    } else {
                    SourceAudioControls(model: model, clipID: clipID)
                    Picker("Type", selection: $selection) {
                        Text("Music").tag(AudioLayer.Kind.music)
                        Text("Sound").tag(AudioLayer.Kind.sound)
                    }.pickerStyle(.segmented)
                    HStack(spacing: VizSpacing.s8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(VizColors.textSecondary)
                        TextField(String(localized: "Search music and sounds", table: "Viz22"), text: $searchQuery)
                            .textFieldStyle(.plain).autocorrectionDisabled()
                        if !searchQuery.isEmpty {
                            Button { searchQuery = "" } label: { Image(systemName: "xmark.circle.fill") }
                                .frame(width: 44, height: 44).accessibilityLabel(String(localized: "Clear search", table: "Viz22"))
                        }
                    }
                    .padding(.leading, VizSpacing.s12)
                    .frame(minHeight: 48)
                    .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                    if filteredAssets.isEmpty {
                        VStack(spacing: VizSpacing.s12) {
                            Image(systemName: "magnifyingglass").font(.system(size: 32))
                            Text("No audio found", tableName: "Viz22").font(VizTypography.sectionHeading)
                            Text("Try another search.", tableName: "Viz22").font(VizTypography.body)
                        }.foregroundStyle(VizColors.textSecondary).frame(maxWidth: .infinity).padding(VizSpacing.s32)
                    }
                    ForEach(filteredAssets) { asset in
                        HStack(spacing: VizSpacing.s8) {
                            Button {
                                guard let url = Bundle.main.url(forResource: asset.filename, withExtension: "wav") else { return }
                                if playingName == asset.filename { preview?.stop(); playingName = nil }
                                else {
                                    preview?.stop()
                                    preview = try? AVAudioPlayer(contentsOf: url)
                                    preview?.play(); playingName = asset.filename
                                }
                            } label: {
                                Image(systemName: playingName == asset.filename ? "pause.fill" : "play.fill")
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(VizColors.textPrimary)
                            }.accessibilityLabel("Preview \(asset.title)")
                            Text(LocalizedStringKey(asset.title)).font(VizTypography.body).lineLimit(1)
                            Spacer()
                            Button {
                                guard let url = Bundle.main.url(forResource: asset.filename, withExtension: "wav") else { return }
                                recordRecent(asset.id)
                                let ticket = model.reserveSheetAudioImport()
                                Task { await model.addAudio(url: url, name: asset.title, kind: asset.kind, loop: asset.kind == .music, sheetTicket: ticket) }
                            } label: {
                                Image(systemName: model.project.audioLayers.contains(where: { $0.name == asset.title && $0.kind == asset.kind }) ? "checkmark.circle.fill" : "plus.circle")
                                    .font(.system(size: 23, weight: .regular))
                                    .foregroundStyle(VizColors.accent)
                                    .frame(width: 44, height: 44)
                            }
                            .accessibilityLabel(model.project.audioLayers.contains(where: { $0.name == asset.title && $0.kind == asset.kind }) ? "Add another \(asset.title)" : "Add \(asset.title)")
                        }
                        .frame(minHeight: 48)
                        .overlay(alignment: .bottom) { VizColors.separator.frame(height: 1) }
                    }
                    Button { importing = true } label: { Label("Import your audio", systemImage: "folder") }
                        .frame(maxWidth: .infinity).padding(.top, 8)
                    if !model.project.audioLayers.isEmpty {
                        Text("On your timeline").font(.headline).padding(.top, 12)
                        ForEach(model.project.audioLayers) { layer in
                            AudioLayerControls(model: model, layerID: layer.id)
                        }
                    }
                    }
                }.padding(VizSpacing.s16)
            }
            .background(VizDesign.canvas).foregroundStyle(.white)
            .navigationTitle("Sound").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                EditingSheetActions(cancel: { model.finishSheetDraft(apply: false); dismiss() },
                                    apply: { model.finishSheetDraft(apply: true); dismiss() },
                                    canApply: model.pendingSheetAudio == 0)
            }
            .onAppear { model.beginSheetDraft() }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio, .mp3, .wav, .aiff, .mpeg4Audio]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            let ticket = model.reserveSheetAudioImport()
            Task {
                await model.addAudio(url: url, name: url.deletingPathExtension().lastPathComponent, kind: .imported, sheetTicket: ticket)
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
        }
        .onDisappear { preview?.stop() }
        .preferredColorScheme(.dark)
    }

    private var filteredAssets: [BuiltInAudio] {
        let ids = selection == .music ? music : sounds
        let recent = recentAudioIDs.split(separator: ",").map(String.init)
        return ids.filter { searchQuery.isEmpty || $0.replacingOccurrences(of: "_", with: " ").localizedCaseInsensitiveContains(searchQuery) }
            .sorted { left, right in
                let l = recent.firstIndex(of: left) ?? Int.max
                let r = recent.firstIndex(of: right) ?? Int.max
                return l == r ? ids.firstIndex(of: left)! < ids.firstIndex(of: right)! : l < r
            }
            .map { BuiltInAudio(id: $0, title: $0.replacingOccurrences(of: "_", with: " ").capitalized, kind: selection) }
    }

    private func recordRecent(_ id: String) {
        var values = recentAudioIDs.split(separator: ",").map(String.init)
        values.removeAll { $0 == id }
        values.insert(id, at: 0)
        recentAudioIDs = values.prefix(8).joined(separator: ",")
    }
}

private struct SourceAudioControls: View {
    @Bindable var model: EditorModel
    let clipID: UUID?
    private var clip: MainTrackItem? { model.project.mainTrack?.first(where: { $0.id == clipID }) }
    private func edit(_ change: (inout MainTrackItem) -> Void, legacy: (inout VideoProject) -> Void) {
        model.change { project in
            if let clipID, let index = project.mainTrack?.firstIndex(where: { $0.id == clipID }) {
                change(&project.mainTrack![index])
            } else if project.mainTrack == nil { legacy(&project) }
        }
    }
    var body: some View {
        DisclosureGroup {
            VStack(spacing: 12) {
                HStack {
                    Text("Volume", tableName: "Viz21")
                    Slider(value: Binding(get: { clip?.sourceVolume ?? model.project.sourceVolume }, set: { value in edit({ $0.sourceVolume = value }, legacy: { $0.sourceVolume = value }) }), in: 0...1)
                    Text("\(Int(((clip?.sourceVolume ?? model.project.sourceVolume) * 100).rounded()))%")
                        .monospacedDigit().frame(width: 48, alignment: .trailing)
                }
                Toggle(isOn: Binding(get: { clip?.muted ?? model.project.sourceMuted }, set: { value in edit({ $0.muted = value }, legacy: { $0.sourceMuted = value }) })) { Text("Mute", tableName: "Viz21") }
                HStack {
                    Text("Fade in", tableName: "Viz21")
                    Slider(value: Binding(get: { clip?.fadeIn ?? model.project.sourceFadeIn }, set: { value in edit({ $0.fadeIn = value }, legacy: { $0.sourceFadeIn = value }) }),
                           in: 0...min(3, (clip?.timelineDuration ?? model.project.duration) / 2))
                    Text(String(format: "%.1fs", clip?.fadeIn ?? model.project.sourceFadeIn)).monospacedDigit().frame(width: 46)
                }
                HStack {
                    Text("Fade out", tableName: "Viz21")
                    Slider(value: Binding(get: { clip?.fadeOut ?? model.project.sourceFadeOut }, set: { value in edit({ $0.fadeOut = value }, legacy: { $0.sourceFadeOut = value }) }),
                           in: 0...min(3, (clip?.timelineDuration ?? model.project.duration) / 2))
                    Text(String(format: "%.1fs", clip?.fadeOut ?? model.project.sourceFadeOut)).monospacedDigit().frame(width: 46)
                }
            }.font(VizTypography.caption).padding(.vertical, 8)
        } label: { Label { Text("Video sound", tableName: "Viz21") } icon: { VizIcon(.volume) } }
            .tint(VizColors.accent)
            .padding(12).background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.card))
    }
}

private struct AudioLayerControls: View {
    @Bindable var model: EditorModel
    let layerID: UUID
    @State private var expanded: Bool
    init(model: EditorModel, layerID: UUID, initiallyExpanded: Bool = false) {
        self.model = model; self.layerID = layerID; _expanded = State(initialValue: initiallyExpanded)
    }
    private var layer: AudioLayer? { model.project.audioLayers.first { $0.id == layerID } }
    var body: some View {
        if let layer {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 12) {
                    control("Start", value: layer.start, range: model.project.trimStart...max(model.project.trimStart, model.project.trimEnd - 0.05)) { value in edit { $0.start = value } }
                    control("Length", value: layer.duration, range: 0.05...max(0.05, model.project.trimEnd - layer.start)) { value in edit { $0.duration = value } }
                    if let sourceDuration = layer.sourceDuration {
                        control("Trim start", value: layer.sourceOffset, range: 0...max(0, sourceDuration - 0.05)) { value in
                            edit { item in
                                item.sourceOffset = value
                                if !item.loop { item.duration = min(item.duration, max(0.05, sourceDuration - value)) }
                            }
                        }
                    }
                    HStack {
                        Text("Volume").frame(width: 58, alignment: .leading)
                        Slider(value: Binding(get: { layer.volume }, set: { value in edit { $0.volume = value } }), in: 0...1)
                        Text("\(Int((layer.volume * 100).rounded()))%")
                            .monospacedDigit().frame(width: 48, alignment: .trailing)
                    }
                    control("Fade in", value: layer.fadeIn, range: 0...min(3, layer.duration / 2)) { value in edit { $0.fadeIn = value } }
                    control("Fade out", value: layer.fadeOut, range: 0...min(3, layer.duration / 2)) { value in edit { $0.fadeOut = value } }
                    Toggle("Loop", isOn: Binding(get: { layer.loop }, set: { value in edit { $0.loop = value } })).tint(.mint)
                    Toggle("Mute", isOn: Binding(get: { layer.muted }, set: { value in edit { $0.muted = value } })).tint(.mint)
                    HStack {
                        Button("Duplicate") { model.change { project in
                            guard let item = project.audioLayers.first(where: { $0.id == layerID }) else { return }
                            var copy = item; copy.id = UUID(); copy.start = min(project.trimEnd - 0.05, item.start + 0.5)
                            project.audioLayers.append(copy)
                        } }
                        Spacer()
                        Button("Delete", role: .destructive) { model.change { $0.audioLayers.removeAll { $0.id == layerID } } }
                    }
                }.font(.caption).padding(.vertical, 8)
            } label: { Label(LocalizedStringKey(layer.name), systemImage: layer.kind == .music ? "music.note" : "waveform") }
                .tint(.mint)
                .padding(12).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
        }
    }
    private func edit(_ update: (inout AudioLayer) -> Void) {
        model.change { project in
            guard let index = project.audioLayers.firstIndex(where: { $0.id == layerID }) else { return }
            update(&project.audioLayers[index])
        }
    }
    private func control(_ title: String, value: Double, range: ClosedRange<Double>, update: @escaping @MainActor @Sendable (Double) -> Void) -> some View {
        HStack {
            Text(LocalizedStringKey(title)).frame(width: 58, alignment: .leading)
            Slider(value: Binding(get: { value }, set: update), in: range)
            Text(String(format: "%.1f", value)).monospacedDigit().frame(width: 32)
        }
    }
}
