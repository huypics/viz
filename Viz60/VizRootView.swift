import SwiftUI
import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

private enum VizTab: String {
    case projects, filters, settings
}

struct VizRootView: View {
    @AppStorage("viz.appearance") private var appearance = "system"
    @AppStorage("viz.selectedTab") private var selectedTab = VizTab.projects.rawValue

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { ProjectsHome() }
                .tabItem { Label { Text("Projects") } icon: { VizIcon.film.image } }
                .tag(VizTab.projects.rawValue)
            NavigationStack { VizFiltersHome() }
                .tabItem { Label { Text("Filters") } icon: { VizIcon.trim.image } }
                .tag(VizTab.filters.rawValue)
            NavigationStack { VizSettingsHome() }
                .tabItem { Label { Text("Settings") } icon: { VizIcon.adjust.image } }
                .tag(VizTab.settings.rawValue)
        }
        .tint(VizWorkspaceStyle.accent)
        .preferredColorScheme(appearance == "system" ? nil : (appearance == "light" ? .light : .dark))
    }
}

private struct VizFiltersHome: View {
    @State private var selected: VizLook?
    @State private var sampleImage: UIImage?
    private let looks = VizLook.allCases

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Filters").font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("A starting point for your next edit").font(.subheadline).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 16) {
                    ForEach(looks) { look in
                        Button { selected = look } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ZStack(alignment: .bottomLeading) {
                                    FilterPreviewTile(sample: sampleImage, look: look, strength: 1)
                                    if selected?.id == look.id {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(VizWorkspaceStyle.accent)
                                            .font(.title3).padding(8)
                                    }
                                }.aspectRatio(1.1, contentMode: .fit)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected?.id == look.id ? VizWorkspaceStyle.accent : .clear, lineWidth: 2))
                                Text(look.name).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(look.name)
                    }
                }
                Text("Looks use Viz’s built-in color adjustments and can be refined per clip in the editor.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(16)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .task { sampleImage = await VizFilterSample.load() }
        .sheet(item: $selected) { look in
            VizLookDetail(look: look, sample: sampleImage).presentationDetents([.medium, .large])
        }
    }
}

enum VizLook: String, CaseIterable, Identifiable {
    case original, vivid, soft, mono
    var id: String { rawValue }
    var name: String { switch self { case .original: "Original"; case .vivid: "Vivid"; case .soft: "Soft"; case .mono: "Mono" } }
    var swatch: LinearGradient {
        let colors: [Color]
        switch self {
        case .original: colors = [Color(red: 0.28, green: 0.55, blue: 0.73), Color(red: 0.88, green: 0.57, blue: 0.34)]
        case .vivid: colors = [Color(red: 0.02, green: 0.72, blue: 0.72), Color(red: 0.98, green: 0.37, blue: 0.26)]
        case .soft: colors = [Color(red: 0.63, green: 0.72, blue: 0.69), Color(red: 0.82, green: 0.68, blue: 0.61)]
        case .mono: colors = [.gray, .black]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var baseAdjustments: ClipAdjustments {
        switch self {
        case .original: return ClipAdjustments()
        case .vivid: return ClipAdjustments(enabled: true, contrast: 1.08, saturation: 1.35)
        case .soft: return ClipAdjustments(enabled: true, brightness: 0.02, contrast: 0.94, saturation: 0.88)
        case .mono: return ClipAdjustments(enabled: true, contrast: 1.04, saturation: 0)
        }
    }
    func adjustments(at strength: Double) -> ClipAdjustments {
        guard self != .original else { return ClipAdjustments() }
        let amount = Float(min(1, max(0, strength)))
        guard amount > 0 else { return ClipAdjustments() }
        let base = baseAdjustments
        return ClipAdjustments(enabled: true,
                               brightness: base.brightness * amount,
                               contrast: 1 + (base.contrast - 1) * amount,
                               saturation: 1 + (base.saturation - 1) * amount)
    }
}

struct VizLookDetail: View {
    let look: VizLook
    let sample: UIImage?
    @State private var showingOriginal = false
    @State private var strength = 1.0
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                FilterPreviewTile(sample: sample,
                                  look: showingOriginal ? .original : look,
                                  strength: showingOriginal ? 1 : strength)
                    .frame(height: 230).clipShape(RoundedRectangle(cornerRadius: 16))
                Text(look.name).font(.title3.weight(.semibold))
                HStack {
                    Text(showingOriginal ? "Original" : look.name).font(.caption.weight(.medium))
                    Spacer()
                    Button(showingOriginal ? "Show filter" : "Before / After") { showingOriginal.toggle() }
                        .font(.caption.weight(.semibold)).accessibilityIdentifier("filters.compare")
                }
                if look != .original {
                    HStack {
                        Text("Intensity").font(.caption).foregroundStyle(.secondary)
                        Slider(value: $strength, in: 0...1).tint(VizWorkspaceStyle.accent).accessibilityLabel("Filter intensity")
                        Text("\(Int(strength * 100))%").font(.caption.monospacedDigit()).frame(width: 36, alignment: .trailing)
                    }
                }
                Spacer(minLength: 0)
            }.padding(20).navigationTitle("Filter preview").navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct VizApplyLooksSheet: View {
    let sourceURL: URL?
    let sourceTime: CMTime
    let apply: (ClipAdjustments) -> Void
    @State private var selected: VizLook?
    @State private var strength = 1.0
    @State private var sample: UIImage?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if let selected {
                    FilterPreviewTile(sample: sample, look: selected, strength: strength)
                        .frame(height: 170).clipShape(RoundedRectangle(cornerRadius: 14)).padding(.horizontal, 16)
                    if selected != .original {
                        HStack {
                            Text("Intensity").font(.caption).foregroundStyle(.secondary)
                            Slider(value: $strength, in: 0...1).tint(VizWorkspaceStyle.accent)
                            Text("\(Int(strength * 100))%").font(.caption.monospacedDigit()).frame(width: 36, alignment: .trailing)
                        }.padding(.horizontal, 16)
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(VizLook.allCases) { look in
                            Button { selected = look; strength = 1 } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    FilterPreviewTile(sample: sample, look: look, strength: 1)
                                        .frame(width: 96, height: 72).clipShape(RoundedRectangle(cornerRadius: 10))
                                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected == look ? VizWorkspaceStyle.accent : .clear, lineWidth: 2))
                                    Text(look.name).font(.caption.weight(.medium)).foregroundStyle(.primary)
                                }.frame(width: 96)
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 16)
                }
                Button("Apply to selected clip") {
                    if let selected { apply(selected.adjustments(at: strength)) }
                    dismiss()
                }.buttonStyle(.borderedProminent).tint(VizWorkspaceStyle.accent)
                    .disabled(selected == nil).padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
            .padding(.top, 10)
            .navigationTitle("Clip filter").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            .task {
                guard let sourceURL else { return }
                sample = await VizFilterSample.load(from: sourceURL, at: sourceTime)
            }
        }
    }
}

private struct FilterPreviewTile: View {
    let sample: UIImage?
    let look: VizLook
    let strength: Double
    @State private var rendered: UIImage?
    private var taskID: String { "\(look.id)-\(Int(strength * 100))-\(sample?.size.width ?? 0)" }
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                look.swatch
                if let rendered {
                    Image(uiImage: rendered).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height).clipped()
                } else if sample == nil {
                    Image(systemName: look == .original ? "sun.max" : "photo")
                        .font(.system(size: 30, weight: .light)).foregroundStyle(.white.opacity(0.8))
                }
            }.frame(width: geometry.size.width, height: geometry.size.height)
        }
        .task(id: taskID) {
            guard let sample else { rendered = nil; return }
            rendered = await VizFilterSample.adjusted(sample, look: look, strength: strength)
        }
        .accessibilityHidden(true)
    }
}

private enum VizFilterSample {
    static func load() async -> UIImage? {
        guard let entries = try? VizProjectCatalog().list() else { return nil }
        for entry in entries {
            let directory = VizProjectCatalog().directory(for: entry.id)
            guard let project = try? TimelineProjectStore(directory: directory).load(), let clip = project.clips.first,
                  clip.filename == URL(fileURLWithPath: clip.filename).lastPathComponent else { continue }
            let time = clip.originalImage == nil ? clip.start.time : .zero
            if let frame = await load(from: directory.appendingPathComponent(clip.filename), at: time) { return frame }
        }
        return nil
    }

    static func load(from url: URL, at time: CMTime) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 540, height: 360)
        guard let frame = try? await generator.image(at: time) else { return nil }
        return UIImage(cgImage: frame.image)
    }

    static func adjusted(_ image: UIImage, look: VizLook, strength: Double) async -> UIImage? {
        let renderTask = Task.detached(priority: .userInitiated) {
            guard let source = CIImage(image: image) else { return image }
            let values = look.adjustments(at: strength)
            let controls = CIFilter.colorControls()
            controls.inputImage = source
            controls.brightness = values.brightness
            controls.contrast = values.contrast
            controls.saturation = values.saturation
            guard let output = controls.outputImage,
                  let cgImage = CIContext().createCGImage(output, from: source.extent) else { return image }
            return UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
        }
        return await renderTask.value
    }
}

private struct VizSettingsHome: View {
    @AppStorage("viz.appearance") private var appearance = "system"
    @State private var infoMessage: String?

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }.pickerStyle(.segmented)
            }
            Section("Editing") {
                LabeledContent("Canvas", value: "Set per project")
                LabeledContent("Project storage", value: "On this device")
                Button { infoMessage = "Imported media and edits are stored locally in separate project folders. Deleting a project removes its app-owned copies; original files are not changed." } label: {
                    Label("About project data", systemImage: "internaldrive")
                }
            }
            Section("Export") {
                LabeledContent("Format", value: "MP4")
                Text("Canvas size and framing are set in each project.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "6.0")
                Button { infoMessage = "Viz stores project edits and imported media on this device. The system photo and file pickers let you choose the items Viz can access." } label: {
                    Label("Privacy", systemImage: "hand.raised")
                }
                Link(destination: URL(string: "https://github.com/huypics/viz")!) {
                    Label("Support & source", systemImage: "questionmark.circle")
                }
                Link(destination: URL(string: "https://github.com/huypics/viz/blob/main/THIRD_PARTY_LICENSES.md")!) {
                    Label("Open-source licenses", systemImage: "doc.text")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Settings")
        .alert("Viz", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(infoMessage ?? "")
        }
    }
}
