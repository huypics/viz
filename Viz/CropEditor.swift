import SwiftUI
import AVFoundation
import CoreImage
import ImageIO
import UIKit
import Combine

/// Draft-only crop editor. The player composition is not rebuilt during gestures.
struct CropEditor: View {
    let item: MainTrackItem
    let project: VideoProject
    let canvasAspect: Double
    let sourceURL: URL
    let sourceTime: Double
    let projectTime: Double
    let cancel: () -> Void
    let apply: (ClipCrop, Double) -> Void
    @State private var crop: ClipCrop
    @State private var angle: Double
    @State private var source: CGImage?
    @State private var preview: UIImage?
    @State private var failed = false
    @State private var frameRevision = 0
    @StateObject private var live: CropLiveController
    @State private var sampleProjectTime: Double

    init(item: MainTrackItem, project: VideoProject, canvasAspect: Double, sourceURL: URL, sourceTime: Double, projectTime: Double,
         cancel: @escaping () -> Void, apply: @escaping (ClipCrop, Double) -> Void) {
        self.item = item; self.project = project; self.canvasAspect = canvasAspect
        self.sourceURL = sourceURL; self.sourceTime = sourceTime; self.projectTime = projectTime
        self.cancel = cancel; self.apply = apply
        _crop = State(initialValue: item.crop ?? ClipCrop())
        _sampleProjectTime = State(initialValue: projectTime)
        _live = StateObject(wrappedValue: CropLiveController(project: project, item: item, projectTime: projectTime))
        let remainder = item.rotationDegrees.truncatingRemainder(dividingBy: 360)
        let normalized = remainder > 180 ? remainder - 360 : remainder < -180 ? remainder + 360 : remainder
        _angle = State(initialValue: normalized)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                GeometryReader { geometry in
                    ZStack {
                        Color.black
                        if let preview {
                            let ratio = preview.size.width / max(1, preview.size.height)
                            let width = min(geometry.size.width, geometry.size.height * ratio)
                            let height = width / max(0.01, ratio)
                            let cropRatio = CGFloat(crop.aspect == .custom ? crop.customRatio : (crop.aspect.ratio ?? source.map { Double($0.width) / Double(max(1, $0.height)) } ?? canvasAspect))
                            ZStack {
                                Image(uiImage: preview).resizable().scaledToFit().opacity(live.isPlaying ? 0 : 1)
                                if live.ready { PlayerCanvas(player: live.player).opacity(live.isPlaying ? 1 : 0) }
                            }.frame(width: width, height: height)
                                .overlay {
                                    let gridWidth = min(width, height * cropRatio)
                                    let gridHeight = gridWidth / max(0.01, cropRatio)
                                    CropGrid().stroke(.white.opacity(0.55), lineWidth: 0.7)
                                        .frame(width: gridWidth, height: gridHeight).allowsHitTesting(false)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 5))
                                .overlay { CropGestureSurface(crop: $crop) }
                                .accessibilityIdentifier("crop.preview")
                                .accessibilityValue(String(format: "zoom %.2f x %.2f y %.2f angle %.1f", crop.zoom, crop.offsetX, crop.offsetY, angle))
                        } else if failed { Text("Could not load this clip.").foregroundStyle(.secondary) }
                        else { ProgressView().tint(VizColors.accent) }
                    }.frame(width: geometry.size.width, height: geometry.size.height)
                }.frame(maxHeight: .infinity)
                if project.mainTrack != nil {
                    HStack(spacing: 12) {
                        Button { live.toggle() } label: { Image(systemName: live.isPlaying ? "pause.fill" : "play.fill").frame(width: 44, height: 44) }
                            .disabled(!live.ready).accessibilityLabel(live.isPlaying ? "Pause" : "Play").accessibilityIdentifier("crop.playback")
                        Text(Self.timeLabel(live.time - live.start)).monospacedDigit().font(VizTypography.caption)
                        Slider(value: Binding(get: { live.time }, set: { live.seek(to: $0); if !live.isPlaying { sampleProjectTime = live.time } }), in: live.start...max(live.start + 0.01, live.end))
                            .disabled(!live.ready).accessibilityIdentifier("crop.seek")
                        Text(Self.timeLabel(live.end - live.start)).monospacedDigit().font(VizTypography.caption)
                    }.padding(.horizontal, 16)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ClipCrop.Aspect.allCases, id: \.self) { aspect in
                            Button(label(aspect)) { crop.aspect = aspect }
                                .font(VizTypography.label).padding(.horizontal, 12).frame(minHeight: 44)
                                .background(crop.aspect == aspect ? VizColors.surfaceSelected : VizColors.surfaceElevated, in: Capsule())
                                .foregroundStyle(crop.aspect == aspect ? VizColors.accent : VizColors.textPrimary)
                                .accessibilityIdentifier("crop.ratio.\(aspect.rawValue)")
                                .accessibilityValue(crop.aspect == aspect ? "Selected" : "Not selected")
                        }
                    }.padding(.horizontal, 16)
                }
                if crop.aspect == .custom {
                    HStack { Text("Ratio"); Slider(value: $crop.customRatio, in: 0.4...2.5).accessibilityIdentifier("crop.customRatio"); Text(String(format: "%.2f", crop.customRatio)).monospacedDigit() }
                        .font(VizTypography.caption).padding(.horizontal, 16)
                }
                HStack {
                    Text("\(Int(angle.rounded()))°").font(VizTypography.timecode).frame(width: 48)
                    Slider(value: $angle, in: -180...180).accessibilityIdentifier("crop.rotation")
                    Button("Reset") { crop = ClipCrop(); angle = 0 }.frame(minWidth: 52, minHeight: 44).accessibilityIdentifier("crop.reset")
                }.padding(.horizontal, 16)
                if project.mainTrack == nil { Text("Frame preview; the project canvas stays the same size.").font(VizTypography.caption).foregroundStyle(VizColors.textSecondary) }
            }
            .padding(.vertical, 8).background(VizColors.backgroundPrimary)
            .navigationTitle("Crop").navigationBarTitleDisplayMode(.inline)
            .toolbar { EditingSheetActions(cancel: cancel, apply: { apply(crop, angle) }, canApply: source != nil) }
            .task { await live.prepare() }
            .task(id: sampleProjectTime) {
                let clipStart = live.start
                let sampleSource = project.mainTrack == nil ? sourceTime : item.sourceIn + max(0, sampleProjectTime - clipStart) * item.speed
                let loaded = await CropPreviewRenderer.load(url: sourceURL, kind: item.kind, time: sampleSource)
                guard !Task.isCancelled else { return }
                if let loaded { source = loaded; frameRevision += 1; failed = false }
                else if source == nil { failed = true }
            }
            .onChange(of: crop) { _, value in live.update(crop: value, angle: angle) }
            .onChange(of: angle) { _, value in live.update(crop: crop, angle: value) }
            .onChange(of: live.isPlaying) { _, playing in if !playing { sampleProjectTime = live.time; frameRevision += 1 } }
            .onDisappear { live.stop() }
            .task(id: PreviewKey(crop: crop, angle: angle, frameRevision: frameRevision, isPlaying: live.isPlaying)) {
                guard !live.isPlaying, let source else { return }
                let snapshot = crop, degrees = angle
                let result = await CropRenderActor.shared.renderComposited(source: source, crop: snapshot, angle: degrees,
                                                                           item: item, project: project, time: sampleProjectTime,
                                                                           canvasAspect: canvasAspect)
                guard !Task.isCancelled, let result else { return }
                preview = UIImage(cgImage: result)
            }
        }.tint(VizColors.accent).preferredColorScheme(.dark)
    }
    private static func timeLabel(_ time: Double) -> String { let n = max(0, Int(time.isFinite ? time : 0)); return String(format: "%02d:%02d", n / 60, n % 60) }
    private func label(_ aspect: ClipCrop.Aspect) -> String {
        switch aspect {
        case .original: String(localized: "Original")
        case .landscape: "16:9"
        case .portrait: "9:16"
        case .square: "1:1"
        case .twoThree: "2:3"
        case .threeTwo: "3:2"
        case .custom: String(localized: "Custom")
        }
    }
    private struct PreviewKey: Hashable { let crop: ClipCrop; let angle: Double; let frameRevision: Int; let isPlaying: Bool }
}


@MainActor private final class CropLiveController: ObservableObject {
    let player = AVPlayer()
    let project: VideoProject
    let item: MainTrackItem
    let draft: CropPreviewDraft
    let start: Double
    let end: Double
    @Published var time: Double
    @Published var isPlaying = false
    @Published var ready = false
    private var observer: Any?
    init(project: VideoProject, item: MainTrackItem, projectTime: Double) {
        self.project = project; self.item = item
        start = project.timelineItems.prefix { $0.id != item.id }.reduce(0) { $0 + $1.timelineDuration }
        end = start + item.timelineDuration
        time = min(max(start, projectTime), max(start, end - 0.05))
        draft = CropPreviewDraft(clipID: item.id, crop: item.crop ?? ClipCrop(), angle: item.rotationDegrees)
    }
    func prepare() async {
        guard project.mainTrack != nil, !ready else { return }
        var snapshot = project
        if let i = snapshot.mainTrack?.firstIndex(where: { $0.id == item.id }), item.kind == .image, item.crop == nil {
            snapshot.mainTrack?[i].crop = ClipCrop()
        }
        do {
            let built = try await MainTrackEngine.build(project: snapshot, outputShortSide: 720, cropPreviewDraft: draft)
            guard !Task.isCancelled else { return }
            let item = AVPlayerItem(asset: built.composition); item.videoComposition = built.videoComposition; item.audioMix = built.audioMix
            player.replaceCurrentItem(with: item)
            await player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            guard !Task.isCancelled else { player.replaceCurrentItem(with: nil); return }
            observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] position in
                Task { @MainActor in
                    guard let self, self.isPlaying, position.seconds.isFinite else { return }
                    if position.seconds >= self.end - 0.03 { self.player.pause(); self.isPlaying = false; self.time = max(self.start, self.end - 0.05) }
                    else { self.time = max(self.start, position.seconds) }
                }
            }
            ready = true
        } catch { ready = false }
    }
    func update(crop: ClipCrop, angle: Double) { draft.update(crop: crop, angle: angle) }
    func toggle() {
        guard ready else { return }
        if isPlaying { player.pause(); isPlaying = false }
        else { if time >= end - 0.1 { seek(to: start) }; isPlaying = true; player.play() }
    }
    func seek(to position: Double) {
        time = min(max(start, position), max(start, end - 0.05))
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }
    func stop() { player.pause(); isPlaying = false; if let observer { player.removeTimeObserver(observer); self.observer = nil } }
}

private struct CropGrid: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path(); path.addRect(rect)
        for fraction in [1.0 / 3, 2.0 / 3] {
            let x = rect.minX + rect.width * fraction, y = rect.minY + rect.height * fraction
            path.move(to: CGPoint(x: x, y: rect.minY)); path.addLine(to: CGPoint(x: x, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: y)); path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }
}

private struct CropGestureSurface: UIViewRepresentable {
    @Binding var crop: ClipCrop
    func makeCoordinator() -> Coordinator { Coordinator(crop: $crop) }
    func makeUIView(context: Context) -> UIView {
        let view = UIView(); view.backgroundColor = .clear
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:)))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        pan.minimumNumberOfTouches = 2; pan.maximumNumberOfTouches = 2
        pinch.delegate = context.coordinator; pan.delegate = context.coordinator
        view.addGestureRecognizer(pinch); view.addGestureRecognizer(pan)
        return view
    }
    func updateUIView(_ view: UIView, context: Context) { context.coordinator.crop = $crop }
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var crop: Binding<ClipCrop>; private var initialZoom = 1.0; private var initialOffset = CGPoint.zero
        private var pinchActive = false; private var panActive = false
        init(crop: Binding<ClipCrop>) { self.crop = crop }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
        @objc func pinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began { initialZoom = crop.wrappedValue.zoom; pinchActive = true }
            if gesture.state == .began || gesture.state == .changed { crop.wrappedValue.zoom = min(10, max(1, initialZoom * gesture.scale)) }
            if gesture.state == .cancelled || gesture.state == .failed { if pinchActive { crop.wrappedValue.zoom = initialZoom }; pinchActive = false }
            if gesture.state == .ended { pinchActive = false }
        }
        @objc func pan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            if gesture.state == .began { initialOffset = CGPoint(x: crop.wrappedValue.offsetX, y: crop.wrappedValue.offsetY); panActive = true }
            if gesture.state == .began || gesture.state == .changed {
                let translation = gesture.translation(in: view)
                crop.wrappedValue.offsetX = min(1, max(-1, initialOffset.x - 2 * translation.x / max(1, view.bounds.width)))
                crop.wrappedValue.offsetY = min(1, max(-1, initialOffset.y + 2 * translation.y / max(1, view.bounds.height)))
            }
            if gesture.state == .cancelled || gesture.state == .failed {
                if panActive { crop.wrappedValue.offsetX = initialOffset.x; crop.wrappedValue.offsetY = initialOffset.y }
                panActive = false
            }
            if gesture.state == .ended { panActive = false }
        }
    }
}

nonisolated private enum CropPreviewRenderer {
    static func load(url: URL, kind: MainTrackItem.Kind, time: Double) async -> CGImage? {
        let worker = Task.detached(priority: .userInitiated) { () async -> CGImage? in
            let image: CGImage?
            if kind == .image {
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 640] as CFDictionary)
            } else {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url)); generator.appliesPreferredTrackTransform = true
                generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
                generator.maximumSize = CGSize(width: 640, height: 640)
                image = try? await VideoFrameGenerator.image(generator, at: CMTime(seconds: max(0, time), preferredTimescale: 600))
            }
            guard !Task.isCancelled else { return nil }
            return image
        }
        return await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
    }
}

/// Serializes preview rendering so obsolete slider updates cannot build an
/// unbounded queue of concurrent Core Image jobs.
actor CropRenderActor {
    static let shared = CropRenderActor()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var cachedProject: VideoProject?
    private var images: ImageOverlayRenderer?
    private var stickers: StickerRenderer?
    private var texts: TextRenderer?
    func render(source: CGImage, crop: ClipCrop, angle: Double) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        let input = CIImage(cgImage: source)
        let output = ClipCropRenderer.apply(input, crop: crop, degrees: angle)
        guard !Task.isCancelled else { return nil }
        return context.createCGImage(output, from: output.extent)
    }
    func renderComposited(source: CGImage, crop: ClipCrop, angle: Double,
                          item: MainTrackItem, project: VideoProject, time: Double,
                          canvasAspect: Double) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        if cachedProject != project {
            cachedProject = project
            images = project.imageOverlays.isEmpty ? nil : ImageOverlayRenderer(project: project)
            stickers = project.stickerLayers.isEmpty ? nil : StickerRenderer(project: project)
            texts = project.textLayers.isEmpty ? nil : TextRenderer(layers: project.textLayers)
        }
        guard !Task.isCancelled else { return nil }
        var draft = item; draft.crop = crop; draft.rotationDegrees = angle
        var grade = project
        grade.filter = item.filterOverride ?? project.filter
        grade.intensity = item.intensityOverride ?? project.intensity
        grade.adjustments = item.adjustmentsOverride ?? project.adjustments
        let ratio = CGFloat(canvasAspect.isFinite ? min(10, max(0.1, canvasAspect)) : 1)
        let canvas = ratio >= 1 ? CGSize(width: 960, height: 960 / ratio) : CGSize(width: 960 * ratio, height: 960)
        let output = ClipFrameCompositor.render(CIImage(cgImage: source), item: draft, canvas: canvas,
                                                grade: grade, before: false, time: time,
                                                images: images, stickers: stickers, texts: texts)
        guard !Task.isCancelled else { return nil }
        return context.createCGImage(output, from: CGRect(origin: .zero, size: canvas))
    }
#if DEBUG
    func profile(source: Data, crop: ClipCrop, angle: Double) -> [Double]? {
        let start = CFAbsoluteTimeGetCurrent()
        guard let input = CIImage(data: source) else { return nil }
        let decoded = CFAbsoluteTimeGetCurrent()
        let output = ClipCropRenderer.apply(input, crop: crop, degrees: angle)
        let setup = CFAbsoluteTimeGetCurrent()
        guard let pixels = context.createCGImage(output, from: output.extent) else { return nil }
        let rendered = CFAbsoluteTimeGetCurrent()
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, pixels, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        let encoded = CFAbsoluteTimeGetCurrent()
        return [decoded - start, setup - decoded, rendered - setup, encoded - rendered].map { $0 * 1000 }
    }
#endif
}
