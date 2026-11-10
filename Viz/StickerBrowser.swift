import DotLottie
import SwiftUI
import UniformTypeIdentifiers

struct StickerBrowser: View {
    @Bindable var model: EditorModel
    @State private var showingProvider = false
    @State private var showingLibrary = false
    @State private var importing = false
    @State private var stickerSearch = ""
    @Environment(\.dismiss) private var dismiss
    private let categories = ["hearts", "emoji", "celebration", "arrows", "sparkles", "travel", "nature", "social", "decorative"]

    init(model: EditorModel) {
        self.model = model
        #if DEBUG
        if ProcessInfo.processInfo.arguments.last == "provider" { _showingProvider = State(initialValue: true) }
        if ProcessInfo.processInfo.arguments.last == "stickersLibrary" { _showingLibrary = State(initialValue: true) }
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button { showingProvider = true } label: {
                        Label("Add GIF", systemImage: "sparkles.tv").frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 56).padding(.horizontal, 16)
                            .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                    }
                    Button { showingLibrary = true } label: {
                        Label("Add Sticker", systemImage: "heart.circle").frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 56).padding(.horizontal, 16)
                            .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                    }
                    if !model.project.stickerLayers.isEmpty {
                        Text("On your video").font(.headline).padding(.top, 10)
                        ForEach(model.project.stickerLayers) { layer in
                            StickerLayerControls(model: model, layerID: layer.id)
                        }
                    }
                }.padding(20)
            }
            .background(VizDesign.canvas).foregroundStyle(.white)
            .navigationTitle("Sticker").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .sheet(isPresented: $showingProvider) { StickerProviderBrowser(model: model).presentationDetents([.large]) }
        .sheet(isPresented: $showingLibrary) { library }
        .preferredColorScheme(.dark)
    }

    private var library: some View {
        NavigationStack {
            ScrollView {
                HStack(spacing: VizSpacing.s8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(VizColors.textSecondary)
                    TextField("Search stickers", text: $stickerSearch)
                        .textFieldStyle(.plain)
                    if !stickerSearch.isEmpty {
                        Button { stickerSearch = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .frame(width: 44, height: 44)
                            .accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, VizSpacing.s12)
                .frame(minHeight: 48)
                .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(categories.filter { stickerSearch.isEmpty || $0.localizedCaseInsensitiveContains(stickerSearch) }, id: \.self) { name in
                        Button {
                            guard let url = Bundle.main.url(forResource: name, withExtension: "json") ??
                                    Bundle.main.url(forResource: name, withExtension: "lottie") else { return }
                            model.addSticker(url: url, name: name.capitalized)
                            showingLibrary = false
                        } label: {
                            VStack(spacing: 6) {
                                DotLottieAnimation(fileName: name, config: AnimationConfig(autoplay: true, loop: true, width: 128, height: 128)).view()
                                    .frame(width: 86, height: 86)
                                Text(LocalizedStringKey(name.capitalized)).font(.caption).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity).padding(8)
                            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                        }.buttonStyle(.plain)
                    }
                }
                if !stickerSearch.isEmpty && !categories.contains(where: { $0.localizedCaseInsensitiveContains(stickerSearch) }) {
                    VizComponents.EmptyState(symbol: "magnifyingglass", title: "No stickers found", message: "Try another word.")
                }
                Button { importing = true } label: { Label("Import your sticker", systemImage: "folder") }
                    .padding(.top, 16)
                Text("Original Viz animations. You can also use your own .lottie, JSON or image files.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            }.padding(16)
            .background(VizDesign.canvas).foregroundStyle(.white)
            .navigationTitle("Stickers").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { showingLibrary = false } } }
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .png, .jpeg, UTType(filenameExtension: "lottie") ?? .data]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            model.addSticker(url: url, name: url.deletingPathExtension().lastPathComponent)
            if scoped { url.stopAccessingSecurityScopedResource() }
            showingLibrary = false
        }
    }
}

struct StickerLayerControls: View {
    @Bindable var model: EditorModel
    let layerID: UUID
    private var layer: StickerLayer? { model.project.stickerLayers.first { $0.id == layerID } }

    var body: some View {
        if let layer {
            DisclosureGroup {
                VStack(spacing: 10) {
                    control("Start", value: layer.start, range: model.project.trimStart...max(model.project.trimStart, layer.end - 0.1)) { value in edit { $0.start = value } }
                    control("End", value: layer.end, range: min(model.project.trimEnd, layer.start + 0.1)...model.project.trimEnd) { value in edit { $0.end = value } }
                    control("Size", value: layer.width, range: 0.1...0.8) { value in edit { $0.width = value } }
                    control("Rotate", value: layer.rotation, range: -180...180) { value in edit { $0.rotation = value } }
                    control("Opacity", value: layer.opacity, range: 0...1) { value in edit { $0.opacity = value } }
                    Toggle("Loop", isOn: Binding(get: { layer.loop }, set: { value in edit { $0.loop = value } })).tint(.mint)
                    HStack {
                        Button("Duplicate") { model.change { project in
                            guard let item = project.stickerLayers.first(where: { $0.id == layerID }) else { return }
                            var copy = item; copy.id = UUID(); copy.centerX = min(0.95, item.centerX + 0.08)
                            project.stickerLayers.append(copy)
                        } }
                        Spacer()
                        Button("Delete", role: .destructive) { model.change { $0.stickerLayers.removeAll { $0.id == layerID } } }
                    }
                }.font(.caption).padding(.top, 8)
            } label: { Label(LocalizedStringKey(layer.name), systemImage: "heart.circle") }
                .tint(.mint).padding(12)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
        }
    }
    private func edit(_ update: (inout StickerLayer) -> Void) {
        model.change { project in
            guard let index = project.stickerLayers.firstIndex(where: { $0.id == layerID }) else { return }
            update(&project.stickerLayers[index])
        }
    }
    private func control(_ title: String, value: Double, range: ClosedRange<Double>, update: @escaping @MainActor @Sendable (Double) -> Void) -> some View {
        HStack {
            Text(LocalizedStringKey(title)).frame(width: 55, alignment: .leading)
            Slider(value: Binding(get: { value }, set: update), in: range)
            Text(String(format: "%.1f", value)).monospacedDigit().frame(width: 32)
        }
    }
}
