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
                    .background(.clear)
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
    @State private var selected: VizFilmFilter?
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
                    Text("PICS film looks")
                        .font(.system(size: 13, weight: .regular, design: .rounded)).foregroundStyle(VizDesignMetrics.secondaryText)
                }
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(VizFilmFilter.allCases) { look in
                        Button {
                            withAnimation(VizDesignMetrics.quickMotion) { selected = look }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                FilterPreviewTile(sample: sampleImage, look: look, strength: 1)
                                    .aspectRatio(0.82, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: VizDesignMetrics.cardRadius, style: .continuous))
                                    .overlay(alignment: .topTrailing) {
                                        if selected == look {
                                            VizIcon.done.image.resizable().scaledToFit().frame(width: 14, height: 14)
                                                .foregroundStyle(VizDesignMetrics.accent)
                                                .frame(width: 26, height: 26)
                                                .background(.black.opacity(0.72), in: Circle())
                                                .padding(8).accessibilityHidden(true)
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

enum VizFilmFilter: String, CaseIterable, Identifiable {
    case original = "Original"
    case saigonChrome = "Saigon Chrome"
    case golden200 = "Golden 200"
    case pearlPQ = "Pearl PQ"
    case greenHill = "Green Hill"
    case hdf = "HDF"
    case ancientTown = "Ancient Town"
    case cenchrus = "Cenchrus"
    case aphrodite = "Aphrodite"
    case tokyoAlley = "Tokyo Alley"
    case mars = "Mars"
    case monolism = "Monolism"

    var id: String { rawValue }
    var name: String { rawValue }

    var cubeName: String? {
        switch self {
        case .original: nil
        case .saigonChrome: "Saigon_Chrome"
        case .golden200: "Golden_200"
        case .pearlPQ: "Pearl_PQ"
        case .greenHill: "Green_Hill"
        case .hdf: "HDF"
        case .ancientTown: "Ancient_Town"
        case .cenchrus: "Cenchrus"
        case .aphrodite: "Aphrodite"
        case .tokyoAlley: "Tokyo_Alley"
        case .mars: "Mars"
        case .monolism: "Monolism"
        }
    }

    var usesSRGB: Bool {
        switch self {
        case .saigonChrome, .golden200, .pearlPQ, .aphrodite, .tokyoAlley, .mars: true
        case .original, .greenHill, .hdf, .ancientTown, .cenchrus, .monolism: false
        }
    }

    static func cubeName(for name: String) -> String? { allCases.first(where: { $0.rawValue == name })?.cubeName }
    static func usesSRGB(_ name: String) -> Bool { allCases.first(where: { $0.rawValue == name })?.usesSRGB ?? false }

    func applying(to image: CIImage, strength: Double = 1) -> CIImage {
        guard strength > 0 else { return image }
        let graded: CIImage
        switch self {
        case .original: return image
        case .greenHill: graded = Self.greenHill(image)
        case .hdf: graded = VizVideoLUTLibrary.apply(Self.hdf(image), named: "HDF")
        case .ancientTown: graded = Self.ancientTown(image)
        case .cenchrus: graded = Self.cenchrus(image)
        case .monolism: graded = VizVideoLUTLibrary.apply(Self.monolism(image), named: "Monolism")
        default:
            guard let cubeName else { return image }
            graded = VizVideoLUTLibrary.apply(image, named: cubeName, inSRGB: usesSRGB)
        }
        let amount = Float(min(1, max(0, strength)))
        guard amount < 1 else { return graded.cropped(to: image.extent) }
        let blend = CIFilter.dissolveTransition()
        blend.inputImage = image.clampedToExtent()
        blend.targetImage = graded.clampedToExtent()
        blend.time = amount
        return (blend.outputImage ?? graded).cropped(to: image.extent)
    }

    private static func greenHill(_ image: CIImage) -> CIImage {
        let controls = CIFilter.colorControls(); controls.inputImage = image
        controls.saturation = 1; controls.contrast = 1.04; controls.brightness = 0.032
        var result = controls.outputImage ?? image
        let temperature = CIFilter.temperatureAndTint(); temperature.inputImage = result
        temperature.neutral = CIVector(x: 6500, y: 0); temperature.targetNeutral = CIVector(x: 6460, y: 0)
        result = temperature.outputImage ?? result
        let channels = CIFilter.colorMatrix(); channels.inputImage = result
        channels.rVector = CIVector(x: 0.97, y: 0, z: 0, w: 0)
        channels.gVector = CIVector(x: 0, y: 1.08, z: 0, w: 0)
        channels.bVector = CIVector(x: 0, y: 0, z: 0.97, w: 0)
        channels.aVector = CIVector(x: 0, y: 0, z: 0, w: 1); channels.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        result = channels.outputImage ?? result
        let vibrance = CIFilter.vibrance(); vibrance.inputImage = result; vibrance.amount = 0.10
        result = vibrance.outputImage ?? result
        let sharpen = CIFilter.unsharpMask(); sharpen.inputImage = result.clampedToExtent()
        sharpen.radius = 1.15; sharpen.intensity = 0.24
        result = (sharpen.outputImage ?? result).cropped(to: image.extent)
        return VizVideoLUTLibrary.apply(result, named: "Green_Hill").cropped(to: image.extent)
    }

    private static func ancientTown(_ image: CIImage) -> CIImage {
        let extent = image.extent
        let controls = CIFilter.colorControls(); controls.inputImage = image
        controls.saturation = 1; controls.contrast = 1.08; controls.brightness = 0
        var result = controls.outputImage ?? image
        let wb = CIFilter.temperatureAndTint(); wb.inputImage = result
        wb.neutral = CIVector(x: 6500, y: 0); wb.targetNeutral = CIVector(x: 6410, y: 3)
        result = wb.outputImage ?? result
        let tone = CIFilter.toneCurve(); tone.inputImage = result
        tone.point0 = CGPoint(x: 0, y: 0); tone.point1 = CGPoint(x: 0.22, y: 0.224)
        tone.point2 = CGPoint(x: 0.5, y: 0.505); tone.point3 = CGPoint(x: 0.78, y: 0.796)
        tone.point4 = CGPoint(x: 1, y: 1)
        result = (tone.outputImage ?? result).cropped(to: extent)
        result = VizVideoLUTLibrary.apply(result, named: "Ancient_Town")
        return grain(result, extent: extent, strength: 0.24)
    }

    private static func cenchrus(_ image: CIImage) -> CIImage {
        let extent = image.extent
        let controls = CIFilter.colorControls(); controls.inputImage = image
        controls.saturation = 1.02; controls.contrast = 1.04; controls.brightness = 0.01
        var result = controls.outputImage ?? image
        let wb = CIFilter.temperatureAndTint(); wb.inputImage = result
        wb.neutral = CIVector(x: 6500, y: 0); wb.targetNeutral = CIVector(x: 6180, y: 3)
        result = wb.outputImage ?? result
        let tone = CIFilter.toneCurve(); tone.inputImage = result
        tone.point0 = CGPoint(x: 0, y: 0); tone.point1 = CGPoint(x: 0.22, y: 0.22)
        tone.point2 = CGPoint(x: 0.5, y: 0.5); tone.point3 = CGPoint(x: 0.78, y: 0.78)
        tone.point4 = CGPoint(x: 1, y: 0.998)
        result = (tone.outputImage ?? result).cropped(to: extent)
        let channels = CIFilter.colorMatrix(); channels.inputImage = result
        channels.rVector = CIVector(x: 1.02, y: 0, z: 0, w: 0)
        channels.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        channels.bVector = CIVector(x: 0, y: 0, z: 0.99, w: 0)
        channels.aVector = CIVector(x: 0, y: 0, z: 0, w: 1); channels.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        result = (channels.outputImage ?? result).cropped(to: extent)
        result = VizVideoLUTLibrary.apply(result, named: "Cenchrus")
        result = grain(result, extent: extent, strength: 0.08)
        let sharpen = CIFilter.unsharpMask(); sharpen.inputImage = result.clampedToExtent()
        sharpen.radius = 1; sharpen.intensity = 0.18
        return (sharpen.outputImage ?? result).cropped(to: extent)
    }

    private static func hdf(_ image: CIImage) -> CIImage {
        let extent = image.extent
        let exposure = CIFilter.exposureAdjust(); exposure.inputImage = image; exposure.ev = 0.263
        let controls = CIFilter.colorControls(); controls.inputImage = exposure.outputImage ?? image
        controls.saturation = 0.95; controls.contrast = 1.08; controls.brightness = 0.01
        var result = controls.outputImage ?? image
        let recover = CIFilter.highlightShadowAdjust(); recover.inputImage = result
        recover.highlightAmount = 0.72; recover.shadowAmount = 0.176
        result = recover.outputImage ?? result
        let wb = CIFilter.temperatureAndTint(); wb.inputImage = result
        wb.neutral = CIVector(x: 6500, y: 0); wb.targetNeutral = CIVector(x: 6200, y: 0)
        result = wb.outputImage ?? result
        let channels = CIFilter.colorMatrix(); channels.inputImage = result
        channels.rVector = CIVector(x: 1.01, y: 0, z: 0, w: 0); channels.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        channels.bVector = CIVector(x: 0, y: 0, z: 1.035, w: 0); channels.aVector = CIVector(x: 0, y: 0, z: 0, w: 1); channels.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        result = channels.outputImage ?? result
        let tone = CIFilter.toneCurve(); tone.inputImage = result
        tone.point0 = CGPoint(x: 0, y: 0.02); tone.point1 = CGPoint(x: 0.22, y: 0.215)
        tone.point2 = CGPoint(x: 0.5, y: 0.545); tone.point3 = CGPoint(x: 0.78, y: 0.825); tone.point4 = CGPoint(x: 1, y: 0.985)
        result = (tone.outputImage ?? result).cropped(to: extent)
        let vibrance = CIFilter.vibrance(); vibrance.inputImage = result; vibrance.amount = 0.08
        result = vibrance.outputImage ?? result
        let bloom = CIFilter.bloom(); bloom.inputImage = result.clampedToExtent(); bloom.radius = 11; bloom.intensity = 0.306
        result = (bloom.outputImage ?? result).cropped(to: extent)
        let blur = CIFilter.gaussianBlur(); blur.inputImage = result.clampedToExtent(); blur.radius = 0.1782
        result = (blur.outputImage ?? result).cropped(to: extent)
        let sharpen = CIFilter.unsharpMask(); sharpen.inputImage = result.clampedToExtent(); sharpen.radius = 0.78; sharpen.intensity = 0.16
        result = (sharpen.outputImage ?? result).cropped(to: extent)
        result = grain(result, extent: extent, strength: 0.012)
        return result.cropped(to: extent)
    }

    private static func monolism(_ image: CIImage) -> CIImage {
        let extent = image.extent
        let mono = CIFilter.colorControls(); mono.inputImage = image; mono.saturation = 0; mono.contrast = 1.025; mono.brightness = 0
        var result = mono.outputImage ?? image
        let recover = CIFilter.highlightShadowAdjust(); recover.inputImage = result; recover.highlightAmount = 0.90; recover.shadowAmount = 0.045
        result = recover.outputImage ?? result
        let curve = CIFilter.toneCurve(); curve.inputImage = result
        curve.point0 = CGPoint(x: 0, y: 0.002); curve.point1 = CGPoint(x: 0.22, y: 0.165)
        curve.point2 = CGPoint(x: 0.5, y: 0.505); curve.point3 = CGPoint(x: 0.79, y: 0.825); curve.point4 = CGPoint(x: 1, y: 0.995)
        result = (curve.outputImage ?? result).cropped(to: extent)
        let detail = CIFilter.unsharpMask(); detail.inputImage = result.clampedToExtent(); detail.radius = 0.85; detail.intensity = 0.27
        result = (detail.outputImage ?? result).cropped(to: extent)
        return grain(result, extent: extent, strength: 0.038)
    }

    private static func grain(_ image: CIImage, extent: CGRect, strength: CGFloat) -> CIImage {
        let noise = CIFilter.randomGenerator().outputImage ?? CIImage.empty()
        let mono = CIFilter.colorControls(); mono.inputImage = noise; mono.saturation = 0
        let shaped = CIFilter.colorMatrix(); shaped.inputImage = (mono.outputImage ?? noise).cropped(to: extent)
        shaped.rVector = CIVector(x: strength, y: 0, z: 0, w: 0)
        shaped.gVector = CIVector(x: 0, y: strength, z: 0, w: 0)
        shaped.bVector = CIVector(x: 0, y: 0, z: strength, w: 0)
        shaped.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        let gray = (1 - strength) * 0.5; shaped.biasVector = CIVector(x: gray, y: gray, z: gray, w: 0)
        let blend = CIFilter.softLightBlendMode(); blend.inputImage = shaped.outputImage; blend.backgroundImage = image
        return (blend.outputImage ?? image).cropped(to: extent)
    }
}

struct VizLookDetail: View {
    let look: VizFilmFilter
    let sample: UIImage?
    @State private var showingOriginal = false
    @State private var strength = 1.0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(look.name).font(.system(size: 21, weight: .semibold, design: .rounded)).tracking(-0.2)
                    Text(look == .original ? "Original footage" : "Intensity preview")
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
    let initialFilterName: String?
    let initialIntensity: Double
    let apply: (VizFilmFilter, Double, Bool) -> Void
    @State private var selected: VizFilmFilter
    @State private var strength: Double
    @State private var showingOriginal = false
    @State private var applyToAll = false
    @State private var sample: UIImage?
    @Environment(\.dismiss) private var dismiss

    init(sourceURL: URL?, sourceTime: CMTime, initialFilterName: String?, initialIntensity: Double,
         apply: @escaping (VizFilmFilter, Double, Bool) -> Void) {
        self.sourceURL = sourceURL
        self.sourceTime = sourceTime
        self.initialFilterName = initialFilterName
        self.initialIntensity = initialIntensity
        self.apply = apply
        _selected = State(initialValue: VizFilmFilter.allCases.first(where: { $0.rawValue == initialFilterName }) ?? .original)
        _strength = State(initialValue: min(1, max(0, initialIntensity)))
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(.secondary.opacity(0.7)).frame(width: 36, height: 4)
                .padding(.top, 14).padding(.bottom, 8)
                .accessibilityHidden(true)
            HStack {
                Button { dismiss() } label: {
                    Image("LUCCancel").resizable().scaledToFit().frame(width: 16, height: 16)
                        .frame(width: 44, height: 44)
                }
                    .accessibilityLabel("Cancel filter selection")
                    .accessibilityIdentifier("clip.filter.cancel")
                Spacer()
                Text("Filters").font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer()
                Button {
                    apply(selected, strength, applyToAll); dismiss()
                } label: {
                    Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Apply filter")
                .accessibilityIdentifier("clip.filter.apply")
            }
            .frame(height: 44).padding(.horizontal, 16)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 20), count: 3), spacing: 12) {
                    ForEach(VizFilmFilter.allCases) { look in
                        Button {
                            selected = look
                            strength = 1
                            showingOriginal = false
                        } label: {
                            VStack(spacing: 5) {
                                FilterPreviewTile(sample: sample,
                                                  look: showingOriginal && selected == look ? .original : look,
                                                  strength: selected == look ? strength : 1)
                                    .frame(height: 143)
                                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(selected == look ? VizDesignMetrics.accent : VizDesignMetrics.hairline,
                                                          lineWidth: selected == look ? 2 : 0.8)
                                    }
                                Text(look.name).font(.system(size: 10, weight: selected == look ? .semibold : .medium, design: .rounded))
                                    .lineLimit(2).multilineTextAlignment(.center).foregroundStyle(.primary)
                                    .frame(height: 25)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(VizPressStyle())
                        .accessibilityIdentifier("clip.filter.\(look.rawValue)")
                        .accessibilityAddTraits(selected == look ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 10)
            }

            if selected != .original {
                HStack(spacing: 8) {
                    Button(showingOriginal ? "Show filter" : "Original") { showingOriginal.toggle() }
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .frame(width: 54, alignment: .leading)
                        .accessibilityIdentifier("clip.filter.compare")
                    Slider(value: $strength, in: 0...1).tint(VizDesignMetrics.accent)
                        .accessibilityLabel("Filter intensity").accessibilityIdentifier("clip.filter.intensity")
                    Text("\(Int(strength * 100))%")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .frame(width: 34, alignment: .trailing)
                }
                .frame(height: 40).padding(.horizontal, 14)
            }
            Toggle("Apply to all clips", isOn: $applyToAll)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .tint(VizDesignMetrics.accent)
                .padding(.horizontal, 20).padding(.bottom, 10)
        }
        .background(.ultraThinMaterial)
        .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .task {
            guard let sourceURL else { return }
            sample = await VizFilterSample.load(from: sourceURL, at: sourceTime)
        }
    }
}

private struct FilterPreviewTile: View {
    let sample: UIImage?
    let look: VizFilmFilter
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
        if let image = UIImage(named: "LUTPreviewReference") { return image }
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

    static func adjusted(_ image: UIImage, look: VizFilmFilter, strength: Double) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            guard let source = CIImage(image: image) else { return image }
            let output = look.applying(to: source, strength: strength)
            guard let cgImage = CIContext().createCGImage(output, from: source.extent) else { return image }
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
