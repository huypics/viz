import SwiftUI
import AVFoundation
import CoreImage
import ImageIO
import UIKit

/// Draft-only crop editor. The player composition is not rebuilt during gestures.
struct CropEditor: View {
    let item: MainTrackItem
    let sourceURL: URL
    let sourceTime: Double
    let cancel: () -> Void
    let apply: (ClipCrop, Double) -> Void
    @State private var crop: ClipCrop
    @State private var angle: Double
    @State private var source: Data?
    @State private var preview: UIImage?
    @State private var failed = false

    init(item: MainTrackItem, sourceURL: URL, sourceTime: Double,
         cancel: @escaping () -> Void, apply: @escaping (ClipCrop, Double) -> Void) {
        self.item = item; self.sourceURL = sourceURL; self.sourceTime = sourceTime
        self.cancel = cancel; self.apply = apply
        _crop = State(initialValue: item.crop ?? ClipCrop())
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
                            Image(uiImage: preview).resizable().scaledToFit()
                                .frame(width: width, height: height)
                                .overlay { CropGrid().stroke(.white.opacity(0.55), lineWidth: 0.7).allowsHitTesting(false) }
                                .clipShape(RoundedRectangle(cornerRadius: 5))
                                .overlay { CropGestureSurface(crop: $crop) }
                                .accessibilityIdentifier("crop.preview")
                                .accessibilityValue(String(format: "zoom %.2f x %.2f y %.2f angle %.1f", crop.zoom, crop.offsetX, crop.offsetY, angle))
                        } else if failed { Text("Could not load this clip.").foregroundStyle(.secondary) }
                        else { ProgressView().tint(VizColors.accent) }
                    }.frame(width: geometry.size.width, height: geometry.size.height)
                }.frame(maxHeight: .infinity)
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
                Text("Source preview; the project canvas stays the same size.").font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
            }
            .padding(.vertical, 8).background(VizColors.backgroundPrimary)
            .navigationTitle("Crop").navigationBarTitleDisplayMode(.inline)
            .toolbar { EditingSheetActions(cancel: cancel, apply: { apply(crop, angle) }, canApply: source != nil) }
            .task { source = await CropPreviewRenderer.load(url: sourceURL, kind: item.kind, time: sourceTime); failed = source == nil }
            .task(id: PreviewKey(crop: crop, angle: angle, sourceHash: source?.hashValue)) {
                guard let source else { return }
                let snapshot = crop, degrees = angle
                let result = await CropRenderActor.shared.render(source: source, crop: snapshot, angle: degrees)
                guard !Task.isCancelled, let result else { return }
                preview = UIImage(data: result)
            }
        }.tint(VizColors.accent).preferredColorScheme(.dark)
    }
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
    private struct PreviewKey: Hashable { let crop: ClipCrop; let angle: Double; let sourceHash: Int? }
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
        init(crop: Binding<ClipCrop>) { self.crop = crop }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
        @objc func pinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began { initialZoom = crop.wrappedValue.zoom }
            if gesture.state == .began || gesture.state == .changed { crop.wrappedValue.zoom = min(10, max(1, initialZoom * gesture.scale)) }
        }
        @objc func pan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            if gesture.state == .began { initialOffset = CGPoint(x: crop.wrappedValue.offsetX, y: crop.wrappedValue.offsetY) }
            if gesture.state == .began || gesture.state == .changed {
                let translation = gesture.translation(in: view)
                crop.wrappedValue.offsetX = min(1, max(-1, initialOffset.x - 2 * translation.x / max(1, view.bounds.width)))
                crop.wrappedValue.offsetY = min(1, max(-1, initialOffset.y + 2 * translation.y / max(1, view.bounds.height)))
            }
        }
    }
}

nonisolated private enum CropPreviewRenderer {
    static func load(url: URL, kind: MainTrackItem.Kind, time: Double) async -> Data? {
        let worker = Task.detached(priority: .userInitiated) { () async -> Data? in
            let image: CGImage?
            if kind == .image {
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 640] as CFDictionary)
            } else {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url)); generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 640, height: 640)
                image = try? await VideoFrameGenerator.image(generator, at: CMTime(seconds: max(0, time), preferredTimescale: 600))
            }
            guard !Task.isCancelled, let image else { return nil }
            let bytes = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(dest, image, nil)
            return CGImageDestinationFinalize(dest) ? bytes as Data : nil
        }
        return await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
    }
}

/// Serializes preview rendering so obsolete slider updates cannot build an
/// unbounded queue of concurrent Core Image jobs.
actor CropRenderActor {
    static let shared = CropRenderActor()
    private let context = CIContext(options: [.cacheIntermediates: false])
    func render(source: Data, crop: ClipCrop, angle: Double) -> Data? {
        guard !Task.isCancelled, let input = CIImage(data: source) else { return nil }
        let output = ClipCropRenderer.apply(input, crop: crop, degrees: angle)
        guard !Task.isCancelled else { return nil }
        return context.pngRepresentation(of: output, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
    }
}
