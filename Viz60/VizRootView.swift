import SwiftUI
import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

struct VizRootView: View {
    @AppStorage("viz.appearance") private var appearance = "system"
    @State private var selectedTab = VizRootTab.projects.rawValue
    @State private var editorIsActive = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                ProjectsHome(editorRouteChanged: { editorIsActive = $0 })
            }
            .toolbar(.hidden, for: .tabBar)
            .tabItem { Label("Projects", image: "square.grid.2x2") }
            .tag(VizRootTab.projects.rawValue)

            NavigationStack { VizFiltersHome(isActive: selectedTab == VizRootTab.filters.rawValue) }
                .toolbar(.hidden, for: .tabBar)
                .tabItem { Label("Filters", image: "slider.horizontal.3") }
                .tag(VizRootTab.filters.rawValue)

            NavigationStack { VizSettingsHome() }
                .toolbar(.hidden, for: .tabBar)
                .tabItem { Label("Settings", image: "gearshape") }
                .tag(VizRootTab.settings.rawValue)
        }
        .toolbar(.hidden, for: .tabBar)
        .background(VizDesignMetrics.pageBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !editorIsActive {
                VizBottomNavigation(selection: $selectedTab)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6).padding(.bottom, 3)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .tint(VizDesignMetrics.accent)
        .preferredColorScheme(editorIsActive ? .dark : (appearance == "system" ? nil : (appearance == "light" ? .light : .dark)))
        .animation(VizDesignMetrics.quickMotion, value: editorIsActive)
        .onAppear {
            if VizRootTab(rawValue: selectedTab) == nil { selectedTab = VizRootTab.projects.rawValue }
        }
        .accessibilityIdentifier("viz.root")
    }
}

private struct VizFiltersHome: View {
    let isActive: Bool
    @State private var selected: VizLook?
    @State private var sampleImage: UIImage?
    @State private var isLoadingSample = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Filters")
                        .font(.system(size: 26, weight: .bold, design: .rounded)).tracking(-0.4)
                        .accessibilityAddTraits(.isHeader).accessibilityIdentifier("filters.title")
                    Text("Color, shaped to your clip.")
                        .font(.system(size: 13, weight: .regular, design: .rounded)).foregroundStyle(VizDesignMetrics.secondaryText)
                }
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(VizLook.allCases) { look in
                        Button {
                            withAnimation(VizDesignMetrics.quickMotion) { selected = look }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                FilterPreviewTile(sample: sampleImage, look: look, strength: 1)
                                    .aspectRatio(0.82, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: VizDesignMetrics.cardRadius, style: .continuous))
                                    .overlay(alignment: .topTrailing) {
                                        if selected == look {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 20, weight: .semibold)).symbolRenderingMode(.palette)
                                                .foregroundStyle(VizDesignMetrics.accent, .black.opacity(0.48))
                                                .padding(9).accessibilityHidden(true)
                                        }
                                    }
                                    .overlay(RoundedRectangle(cornerRadius: VizDesignMetrics.cardRadius, style: .continuous)
                                        .strokeBorder(selected == look ? VizDesignMetrics.accent : VizDesignMetrics.hairline,
                                                      lineWidth: selected == look ? 2 : 0.8))
                                    .shadow(color: selected == look ? VizDesignMetrics.accent.opacity(0.15) : .clear, radius: 8, x: 0, y: 3)
                                Text(look.name).font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.primary).lineLimit(1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(VizPressStyle())
                        .accessibilityLabel("\(look.name) filter preview")
                        .accessibilityIdentifier("filters.look.\(look.rawValue)")
                    }
                }
                HStack(spacing: 6) {
                    VizIcon.adjust.image.resizable().scaledToFit().frame(width: 13, height: 13)
                    Text(sampleImage == nil ? "Preview a clip in a project to see the color treatment." : "Viz color controls · adjustable per clip")
                        .font(.system(size: 11, weight: .medium, design: .rounded)).lineLimit(2)
                        .accessibilityIdentifier(sampleImage == nil ? "filters.sample.loading" : "filters.sample.ready")
                }
                .foregroundStyle(VizDesignMetrics.secondaryText)
                .padding(.top, 1)
            }
            .padding(.horizontal, VizDesignMetrics.pageInset)
            .padding(.top, 12).padding(.bottom, 20)
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
        }
        .background(VizDesignMetrics.pageBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task(id: isActive) {
            guard isActive, sampleImage == nil, !isLoadingSample else { return }
            isLoadingSample = true
            sampleImage = await VizFilterSample.load()
            isLoadingSample = false
        }
        .sheet(item: $selected) { look in
            VizLookDetail(look: look, sample: sampleImage)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

enum VizLook: String, CaseIterable, Identifiable {
    case original, vivid, soft, mono
    var id: String { rawValue }
    var name: String {
        switch self { case .original: "Original"; case .vivid: "Vivid"; case .soft: "Soft"; case .mono: "Mono" }
    }
    var baseAdjustments: ClipAdjustments {
        switch self {
        case .original: ClipAdjustments()
        case .vivid: ClipAdjustments(enabled: true, contrast: 1.08, saturation: 1.35)
        case .soft: ClipAdjustments(enabled: true, brightness: 0.02, contrast: 0.94, saturation: 0.88)
        case .mono: ClipAdjustments(enabled: true, contrast: 1.04, saturation: 0)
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
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(look.name).font(.system(size: 21, weight: .semibold, design: .rounded)).tracking(-0.2)
                    Text(look == .original ? "Unadjusted source" : "Built with Viz color controls")
                        .font(.system(size: 12, weight: .regular, design: .rounded)).foregroundStyle(VizDesignMetrics.secondaryText)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(VizDesignMetrics.accent)
                    .accessibilityIdentifier("filters.detail.done")
            }
            FilterPreviewTile(sample: sample, look: showingOriginal ? .original : look, strength: strength)
                .frame(height: 205).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(VizDesignMetrics.hairline, lineWidth: 1))
                .accessibilityIdentifier("filters.detail.preview")
            HStack(spacing: 12) {
                Button {
                    withAnimation(VizDesignMetrics.quickMotion) { showingOriginal.toggle() }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: showingOriginal ? "arrow.uturn.backward" : "circle.lefthalf.filled")
                            .font(.system(size: 13, weight: .semibold))
                        Text(showingOriginal ? "Show look" : "Before / After")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12).frame(height: 38)
                    .background(VizDesignMetrics.controlSurface, in: Capsule())
                }
                .buttonStyle(VizPressStyle()).accessibilityIdentifier("filters.compare")
                Spacer()
                if look != .original {
                    Button("Reset") { strength = 1 }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(VizDesignMetrics.secondaryText)
                        .accessibilityIdentifier("filters.reset")
                }
            }
            if look != .original {
                HStack(spacing: 10) {
                    Text("Intensity").font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(VizDesignMetrics.secondaryText)
                    Slider(value: $strength, in: 0...1).tint(VizDesignMetrics.accent)
                        .accessibilityLabel("Filter intensity").accessibilityIdentifier("filters.intensity")
                    Text("\(Int(strength * 100))%")
                        .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                        .frame(width: 35, alignment: .trailing)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, VizDesignMetrics.pageInset).padding(.top, 24).padding(.bottom, 12)
        .frame(maxWidth: 620).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(VizDesignMetrics.pageBackground.ignoresSafeArea())
    }
}

/// Editor entry point is passed the selected clip's own file and timeline time;
/// the gallery tab itself never writes project adjustments.
struct VizApplyLooksSheet: View {
    let sourceURL: URL?
    let sourceTime: CMTime
    let apply: (ClipAdjustments) -> Void
    @State private var selected: VizLook = .original
    @State private var strength = 1.0
    @State private var showingOriginal = false
    @State private var sample: UIImage?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 15) {
                FilterPreviewTile(sample: sample, look: showingOriginal ? .original : selected, strength: strength)
                    .frame(height: 184).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 16)
                HStack {
                    Button(showingOriginal ? "Show look" : "Before / After") { showingOriginal.toggle() }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .accessibilityIdentifier("clip.filter.compare")
                    Spacer()
                    if selected != .original {
                        Button("Reset") { selected = .original; strength = 1 }
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                }.padding(.horizontal, 18)
                if selected != .original {
                    HStack {
                        Text("Intensity").font(.caption).foregroundStyle(.secondary)
                        Slider(value: $strength, in: 0...1).tint(VizDesignMetrics.accent)
                        Text("\(Int(strength * 100))%").font(.caption.monospacedDigit()).frame(width: 36, alignment: .trailing)
                    }.padding(.horizontal, 16)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(VizLook.allCases) { look in
                            Button { selected = look; strength = 1 } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    FilterPreviewTile(sample: sample, look: look, strength: 1)
                                        .frame(width: 90, height: 70).clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .strokeBorder(selected == look ? VizDesignMetrics.accent : VizDesignMetrics.hairline,
                                                          lineWidth: selected == look ? 2 : 0.8))
                                    Text(look.name).font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundStyle(.primary)
                                }.frame(width: 90)
                            }.buttonStyle(VizPressStyle()).accessibilityIdentifier("clip.filter.\(look.rawValue)")
                        }
                    }.padding(.horizontal, 16)
                }
                Button("Apply to selected clip") {
                    apply(selected.adjustments(at: strength)); dismiss()
                }
                .buttonStyle(.borderedProminent).tint(VizDesignMetrics.accent)
                .accessibilityIdentifier("clip.filter.apply")
                .padding(.horizontal, 16)
                Spacer(minLength: 0)
            }
            .padding(.top, 10)
            .background(Color(uiColor: .systemBackground))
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
                VizDesignMetrics.mediaWell
                if let rendered {
                    Image(uiImage: rendered).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height).clipped()
                } else if sample == nil {
                    VStack(spacing: 8) {
                        VizIcon.film.image.resizable().scaledToFit().frame(width: 24, height: 24)
                            .foregroundStyle(.white.opacity(0.58))
                        Text("ADD A CLIP TO PREVIEW")
                            .font(.system(size: 8, weight: .semibold, design: .rounded)).tracking(0.85)
                            .foregroundStyle(.white.opacity(0.48))
                    }
                } else {
                    ProgressView().tint(.white.opacity(0.7))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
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
        generator.maximumSize = CGSize(width: 640, height: 800)
        guard let frame = try? await generator.image(at: time) else { return nil }
        return UIImage(cgImage: frame.image)
    }

    static func adjusted(_ image: UIImage, look: VizLook, strength: Double) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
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
        }.value
    }
}

private struct VizSettingsHome: View {
    @AppStorage("viz.appearance") private var appearance = "system"
    @State private var infoMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                Text("Settings")
                    .font(.system(size: 26, weight: .bold, design: .rounded)).tracking(-0.4)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("settings.title")
                appearanceSection
                VStack(alignment: .leading, spacing: 9) {
                    VizSectionEyebrow(title: "Editing & export")
                    VizSettingsGroup {
                        VizSettingsRow(icon: .frame, title: "Canvas", value: "Per project")
                        VizSettingsDivider()
                        VizSettingsRow(icon: .film, title: "Export format", value: "MP4")
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    VizSectionEyebrow(title: "Your data")
                    VizSettingsGroup {
                        VizSettingsRow(icon: .image, title: "Project storage", value: "On this device")
                        VizSettingsDivider()
                        VizSettingsRow(icon: .layers, title: "Privacy", showsDisclosure: true) {
                            infoMessage = "Your projects and imported media stay on this device. Original files are not changed."
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    VizSectionEyebrow(title: "About Viz")
                    VizSettingsGroup {
                        VizSettingsRow(icon: .film, title: "Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "6.0")
                        VizSettingsDivider()
                        Link(destination: URL(string: "https://github.com/huypics/viz")!) {
                            VizSettingsRow(icon: .audio, title: "Support & source", showsDisclosure: true)
                        }.buttonStyle(.plain).accessibilityIdentifier("settings.support")
                        VizSettingsDivider()
                        Link(destination: URL(string: "https://github.com/huypics/viz/blob/main/THIRD_PARTY_LICENSES.md")!) {
                            VizSettingsRow(icon: .layers, title: "Open-source licenses", showsDisclosure: true)
                        }.buttonStyle(.plain).accessibilityIdentifier("settings.licenses")
                    }
                }
            }
            .padding(.horizontal, VizDesignMetrics.pageInset)
            .padding(.top, 12).padding(.bottom, 20)
            .frame(maxWidth: 620).frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(VizDesignMetrics.pageBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .alert("Your data stays yours", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {
            Button("Done", role: .cancel) { infoMessage = nil }
        } message: { Text(infoMessage ?? "") }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            VizSectionEyebrow(title: "Appearance")
            HStack(spacing: 5) {
                appearanceOption("System", icon: "circle.lefthalf.filled", value: "system")
                appearanceOption("Light", icon: "sun.max", value: "light")
                appearanceOption("Dark", icon: "moon", value: "dark")
            }
            .padding(5)
            .background(VizDesignMetrics.controlSurface.opacity(0.72), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(VizDesignMetrics.hairline, lineWidth: 0.7))
        }
    }

    private func appearanceOption(_ title: String, icon: String, value: String) -> some View {
        let selected = appearance == value
        return Button { withAnimation(VizDesignMetrics.quickMotion) { appearance = value } } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 14, weight: .medium))
                Text(title).font(.system(size: 11, weight: selected ? .semibold : .medium, design: .rounded))
            }
            .foregroundStyle(selected ? VizDesignMetrics.accent : VizDesignMetrics.secondaryText)
            .frame(maxWidth: .infinity).frame(height: 50)
            .background {
                if selected { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(VizDesignMetrics.accent.opacity(0.12)) }
            }
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(VizPressStyle())
        .accessibilityLabel("\(title) appearance")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings.appearance.\(value)")
    }
}
