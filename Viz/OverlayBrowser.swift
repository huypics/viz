import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct OverlayBrowser: View {
    @Bindable var model: EditorModel
    @State private var photo: PhotosPickerItem?
    @State private var importFiles = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VizSpacing.s16) {
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label("Choose a photo", systemImage: "photo.on.rectangle")
                    }.buttonStyle(VizButtonStyles.Primary())
                    Button { importFiles = true } label: {
                        Label("Choose from Files", systemImage: "folder")
                    }.buttonStyle(VizButtonStyles.Secondary())
                    if model.project.imageOverlays.isEmpty {
                        VizComponents.EmptyState(symbol: "square.on.square", title: "Layer a photo",
                                                 message: "Add a photo or transparent PNG above your video.")
                    } else {
                        Text("On your video").font(VizTypography.sectionHeading)
                        ForEach(model.project.imageOverlays) { layer in
                            layerControls(layer)
                        }
                    }
                }.padding(VizSpacing.s16)
            }
            .background(VizColors.backgroundPrimary).foregroundStyle(VizColors.textPrimary)
            .navigationTitle("Overlay").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await model.addImageOverlay(data: data, fileExtension: "jpg")
                    } else { model.errorMessage = "Could not open that photo." }
                    photo = nil
                }
            }
            .fileImporter(isPresented: $importFiles, allowedContentTypes: [.image, .png, .jpeg, .heic]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                Task {
                    if let data = try? Data(contentsOf: url) {
                        await model.addImageOverlay(data: data, fileExtension: url.pathExtension.isEmpty ? "png" : url.pathExtension)
                    } else { model.errorMessage = "Could not open that image." }
                    if scoped { url.stopAccessingSecurityScopedResource() }
                }
            }
        }.preferredColorScheme(.dark)
    }

    private func layerControls(_ layer: ImageOverlayLayer) -> some View {
        VStack(alignment: .leading, spacing: VizSpacing.s12) {
            Label("Photo", systemImage: "photo")
                .font(VizTypography.label)
            control("Start", value: layer.start,
                    range: model.project.trimStart...max(model.project.trimStart, layer.end - 0.1)) { edit(layer.id, \.start, $0) }
            control("End", value: layer.end,
                    range: min(model.project.trimEnd, layer.start + 0.1)...model.project.trimEnd) { edit(layer.id, \.end, $0) }
            control("Size", value: layer.width, range: 0.1...1) { edit(layer.id, \.width, $0) }
            control("Rotate", value: layer.rotation, range: -180...180) { edit(layer.id, \.rotation, $0) }
            control("Opacity", value: layer.opacity, range: 0...1) { edit(layer.id, \.opacity, $0) }
            HStack {
                Button("Send backward") { move(layer.id, direction: -1) }
                Spacer()
                Button("Bring forward") { move(layer.id, direction: 1) }
            }.font(VizTypography.caption)
            HStack {
                Button("Duplicate") { model.change { project in
                    guard let item = project.imageOverlays.first(where: { $0.id == layer.id }) else { return }
                    var copy = item; copy.id = UUID(); copy.centerX = min(0.95, item.centerX + 0.08)
                    project.imageOverlays.append(copy)
                } }.buttonStyle(VizButtonStyles.Secondary())
                Button("Delete") { model.change { $0.imageOverlays.removeAll { $0.id == layer.id } } }
                    .buttonStyle(VizButtonStyles.Destructive())
            }
        }.padding(VizSpacing.s16)
            .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.card))
    }

    private func edit(_ id: UUID, _ key: WritableKeyPath<ImageOverlayLayer, Double>, _ value: Double) {
        model.change { project in
            guard let index = project.imageOverlays.firstIndex(where: { $0.id == id }) else { return }
            project.imageOverlays[index][keyPath: key] = value
        }
    }

    private func move(_ id: UUID, direction: Int) {
        model.change { project in
            guard let index = project.imageOverlays.firstIndex(where: { $0.id == id }) else { return }
            let next = index + direction
            guard project.imageOverlays.indices.contains(next) else { return }
            project.imageOverlays.swapAt(index, next)
        }
    }

    private func control(_ title: LocalizedStringKey, value: Double, range: ClosedRange<Double>,
                         update: @escaping @MainActor @Sendable (Double) -> Void) -> some View {
        HStack {
            Text(title).font(VizTypography.caption).frame(width: 52, alignment: .leading)
            Slider(value: Binding(get: { value }, set: update), in: range)
            Text(String(format: "%.1f", value)).font(VizTypography.timecode).frame(width: 36)
        }
    }
}
