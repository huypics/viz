import SwiftUI
import AVKit
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import Metal
import MetalPetal
import AudioToolbox
import Translation

/// Shared tokens for the editing workspace; media pixels are never tinted.
enum VizWorkspaceStyle {
    static let background = Color(uiColor: .systemBackground)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let accent = VizDesignMetrics.accent
    static let corner = VizDesignMetrics.controlRadius
    static let spacing: CGFloat = 8
}

/// Lucide icons shared with PICS; native symbols cover playback controls without a matching PICS asset.
enum VizIcon {
    case split, trim, duration, speed, frame, adjust, duplicate, delete, audio, image, add, text
    case undo, redo, play, pause, film, more, earlier, later, volume, mute, layers, done, zoom, aperture, settings, projects, transition

    private var assetName: String {
        switch self {
        case .split: "huge-scissor"
        case .layers: "huge-layers-01"
        case .trim: "huge-crop"
        case .duration: "LUCClock"
        case .frame: "LUCCrop"
        case .speed: "huge-dashboard-speed-01"
        case .adjust: "huge-sliders-horizontal"
        case .duplicate: "huge-copy-01"
        case .delete: "LUCDelete"
        case .audio: "LUCMusic2"
        case .image: "LUCImage"
        case .film: "huge-film-01"
        case .add: "LUCPlus"
        case .undo: "huge-undo-02"
        case .earlier: "huge-arrow-left-01"
        case .redo: "huge-redo-02"
        case .play: "huge-play"
        case .pause: "huge-pause"
        case .more: "huge-more-horizontal"
        case .later: "huge-arrow-right-01"
        case .volume: "huge-volume-01"
        case .mute: "huge-volume-off"
        case .done: "LUCCheck"
        case .zoom: "huge-zoom-in-area"
        case .aperture: "LUCAperture"
        case .text: "LUCType"
        case .settings: "LUCSettings"
        case .projects: "LUCProjects"
        case .transition: "arrow.left.and.right"
        }
    }
    var image: Image {
            assetName.hasPrefix("LUC") || assetName.hasPrefix("huge-")
                ? Image(assetName).renderingMode(.template)
                : Image(systemName: assetName)
    }
}

private struct VizToolLabel: View {
    let title: String
    let icon: VizIcon
    var body: some View {
        Label { Text(title) } icon: { icon.image.resizable().scaledToFit().frame(width: 22, height: 22) }
    }
}

private struct WorkspaceToolStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.lineLimit(1).padding(.horizontal, 8).frame(minHeight: 52)
            .background(configuration.isPressed ? VizWorkspaceStyle.surface.opacity(0.62) : .clear, in: RoundedRectangle(cornerRadius: VizWorkspaceStyle.corner))
            .vizLiquidGlass(in: RoundedRectangle(cornerRadius: VizWorkspaceStyle.corner, style: .continuous))
            .foregroundStyle(enabled ? Color.white : Color.white.opacity(0.35))
            .contentShape(Rectangle())
    }
}

private struct ImportToolLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 2) {
            configuration.icon.font(.system(size: 15, weight: .medium))
            configuration.title.font(.caption2.weight(.medium)).lineLimit(1)
        }
    }
}

private struct ContextToolLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 4) {
            configuration.icon.frame(width: 22, height: 22)
            configuration.title.font(.system(size: 11, weight: .medium, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.82).multilineTextAlignment(.center).frame(height: 14)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ContextToolWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = 72
}

private extension EnvironmentValues {
    var contextToolWidth: CGFloat {
        get { self[ContextToolWidthKey.self] }
        set { self[ContextToolWidthKey.self] = newValue }
    }
}

private struct ContextToolStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.contextToolWidth) private var width
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(width: width, height: 56)
            .foregroundStyle(enabled ? Color.white : Color.white.opacity(0.35))
            .background(configuration.isPressed ? VizWorkspaceStyle.surface : .clear,
                        in: RoundedRectangle(cornerRadius: VizWorkspaceStyle.corner))
            .vizLiquidGlass(in: RoundedRectangle(cornerRadius: VizWorkspaceStyle.corner, style: .continuous))
            .contentShape(Rectangle())
    }
}

private struct TimelineCenterPlayhead: View {
    var body: some View {
        Rectangle()
            .fill(VizWorkspaceStyle.accent)
            .frame(width: 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> PlayerLayerView {
        let view = PlayerLayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }
    func updateUIView(_ view: PlayerLayerView, context: Context) {
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
    }
}

private final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }
}

private struct ExportSettingsSheet: View {
    let resolution: String
    let frameRate: Int
    let canExport: Bool
    let canChangeResolution: Bool
    let setResolution: (Double) -> Void
    let setFrameRate: (Int) -> Void
    let export: () -> Void
    @Environment(\.dismiss) private var dismiss
    private let choices: [(String, Double)] = [("HD", 720), ("2K", 1440), ("4K", 2160)]

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(.secondary.opacity(0.62)).frame(width: 32, height: 4)
                .padding(.top, 9).padding(.bottom, 3).accessibilityHidden(true)
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Image("LUCCancel").resizable().scaledToFit().frame(width: 15, height: 15)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Close export settings")
                .accessibilityIdentifier("timeline.export.close")
                Spacer(minLength: 0)
                Text("Export").font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
                Text("MP4").font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary).frame(width: 44, height: 44)
            }
            .padding(.horizontal, 16).frame(height: 44)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("Resolution").font(.system(size: 11, weight: .medium, design: .rounded))
                    Spacer()
                    Text(resolution).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(VizWorkspaceStyle.accent)
                }.foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach(choices, id: \.0) { label, size in
                        Button { setResolution(size) } label: {
                            Text(label).font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(resolution == label ? Color.black : Color.white.opacity(0.72))
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(resolution == label ? VizWorkspaceStyle.accent : .clear,
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).disabled(!canChangeResolution)
                        .accessibilityAddTraits(resolution == label ? .isSelected : [])
                    }
                }
                .padding(4)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier("timeline.export.resolution")
            }
            .padding(.horizontal, 20).padding(.top, 5)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Frame rate").font(.system(size: 11, weight: .medium, design: .rounded))
                    Spacer()
                    Text("\(frameRate) fps").font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(VizWorkspaceStyle.accent)
                }.foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach([30, 60], id: \.self) { rate in
                        Button { setFrameRate(rate) } label: {
                            Text("\(rate) fps").font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(frameRate == rate ? Color.black : Color.white.opacity(0.72))
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(frameRate == rate ? VizWorkspaceStyle.accent : .clear,
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(frameRate == rate ? .isSelected : [])
                    }
                }
                .padding(4)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityIdentifier("timeline.export.frameRate")
            }
            .padding(.horizontal, 20).padding(.top, 12)

            if !canChangeResolution {
                Text("Resolution is fixed for this source.")
                    .font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 6)
            }

            Button(action: export) {
                HStack(spacing: 8) {
                    Image("LUCArrowUp").resizable().scaledToFit().frame(width: 16, height: 16)
                    Text("Export video").font(.system(size: 12, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 44)
                .background(VizWorkspaceStyle.accent, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(VizPressStyle()).disabled(!canExport)
            .accessibilityIdentifier("timeline.export.confirm")
            .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
        .background(Color(uiColor: .secondarySystemBackground).opacity(0.78))
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.07)).frame(height: 0.5) }
        .accessibilityIdentifier("timeline.exportPopover")
    }
}

struct TimelineEditorView: View {
    @StateObject private var model: TimelineEditorModel
    @Environment(\.dismiss) private var dismiss
    private let projectID: UUID?
    private let initialSelection: [PhotosPickerItem]
    private let initialFileURLs: [URL]
    init(directory: URL? = nil, projectID: UUID? = nil, initialSelection: [PhotosPickerItem] = [], initialFileURLs: [URL] = []) {
        _model = StateObject(wrappedValue: TimelineEditorModel(directory: directory, projectID: projectID))
        self.projectID = projectID
        self.initialSelection = initialSelection
        self.initialFileURLs = initialFileURLs
    }
    @State private var pickingVideo = false
    @State private var pickingAudio = false
    @State private var showingVoiceRecorder = false
    @State private var showingStickerKeyboard = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var photosImporting = false
    @State private var photoImportTask: Task<Void, Never>?
    @State private var pointsPerSecond = 100.0
    @State private var showingTimelineZoom = false
    @State private var showingExportPopover = false
    @State private var showingAllTracks = false
    @State private var chromeVisible = true
    @State private var captionBusy = false
    @State private var captionProgress = 0.0
    @State private var showingCaptionPanel = false
    @State private var captionTranslationConfiguration: TranslationSession.Configuration?
    @State private var pendingCaptionCues: [CaptionCue]?
    @State private var pendingCaptionGroup: UUID?
    @State private var exactSeekText = ""
    @State private var timelineViewportWidth: CGFloat = 0
    @State private var adjusting = false
    @State private var showingFilterPicker = false
    @State private var framingClip: ProjectClip?
    @State private var speedClip: ProjectClip?
    @State private var transitionClip: ProjectClip?
    @State private var editingAudio: ProjectAudio?
    @State private var editingSourceAudio: ProjectClip?
    @State private var selectedAudio: UUID?
    @State private var audioToDelete: ProjectAudio?
    @State private var editingOverlay: ProjectOverlay?
    @State private var overlayToDelete: ProjectOverlay?
    @State private var selectedOverlay: UUID?
    @State private var pickingOverlay = false
    private var previewAspectRatio: CGFloat {
        max(0.5, min(2.4, CGFloat((model.project.canvas?.width ?? 16) / (model.project.canvas?.height ?? 9))))
    }
    private func previewSize(in bounds: CGSize) -> CGSize {
        guard bounds.width > 0, bounds.height > 0 else { return .zero }
        let width = min(bounds.width, bounds.height * previewAspectRatio)
        let height = width / previewAspectRatio
        return CGSize(width: width, height: min(bounds.height, height))
    }
    private var layerCount: Int {
        let overlays = model.project.overlays ?? []
        let visual = overlays.filter { $0.captionGroup == nil }.count
        let captions = Set(overlays.compactMap(\.captionGroup)).count
        return model.project.audio.count + visual + captions
    }
    private var visibleTimelineLayerCount: Int { showingAllTracks ? layerCount : 0 }
    private var visibleTimelineHeight: CGFloat {
        guard showingAllTracks else { return 67 }
        let fullSupportingRows = min(2, layerCount)
        let partialRow: CGFloat = layerCount > fullSupportingRows ? 18 : 0
        return 26 + 41 + CGFloat(fullSupportingRows) * 41 + partialRow
    }
    private var visibleOverlays: [ProjectOverlay] {
        guard showingAllTracks else { return [] }
        return model.project.overlays ?? []
    }
    private var visibleCaptionTracks: [(UUID, [ProjectOverlay])] {
        let grouped = Dictionary(grouping: visibleOverlays.filter { $0.captionGroup != nil }, by: { $0.captionGroup! })
        return grouped.map { ($0.key, $0.value.sorted { $0.start.time.seconds < $1.start.time.seconds }) }
            .sorted {
                let left = $0.1.first?.start.time.seconds ?? 0
                let right = $1.1.first?.start.time.seconds ?? 0
                return left < right
            }
    }
    private var visibleAudioTracks: [ProjectAudio] {
        showingAllTracks ? model.project.audio : []
    }
    private var selectedStillClip: Bool {
        guard let selected = model.project.clips.first(where: { $0.id == model.selected }) else { return false }
        return selected.originalImage != nil
    }
    private var resolutionLabel: String {
        let longSide = max(model.project.canvas?.width ?? 1080, model.project.canvas?.height ?? 1080)
        if longSide >= 2000 { return "4K" }
        if longSide >= 1400 { return "2K" }
        return "HD"
    }
    private var hasContextualSelection: Bool { model.selected != nil || selectedAudio != nil || selectedOverlay != nil }
    private var overlayDeletePresentation: Binding<Bool> {
        Binding<Bool>(get: { self.overlayToDelete != nil }, set: { isPresented in
            if !isPresented { self.overlayToDelete = nil }
        })
    }
    private var audioDeletePresentation: Binding<Bool> {
        Binding<Bool>(get: { self.audioToDelete != nil }, set: { isPresented in
            if !isPresented { self.audioToDelete = nil }
        })
    }
    private var colorStatusTitle: String {
        if model.hasHDRPhoto { return "HDR photo · SDR preview" }
        if model.hasNonSDRPhoto { return "Wide-color photo · SDR preview" }
        if model.usesNonSDRWorkingCopies { return "HDR original · SDR mixed preview" }
        if model.hasHDRVideo { return "HDR video · native preview" }
        return "Wide-color video · native preview"
    }
    @ViewBuilder private var colorStatusBadge: some View {
        if model.hasNonSDRMedia {
            HStack(spacing: 5) {
                Image(systemName: model.hasNonSDRPhoto ? "photo" : "4k.tv")
                Text(colorStatusTitle)
            }
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(.black.opacity(0.74), in: Capsule()).padding(8)
            .accessibilityIdentifier("timeline.colorMode")
        }
    }
    private var seekFailureBadge: some View {
        Group {
            if model.seekFailed {
                Text("Unable to seek. Try again.")
                    .font(.caption).padding(6)
                    .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityIdentifier("timeline.seek.failed")
                    .allowsHitTesting(false)
            }
        }
    }
    private var editorPreview: some View {
        GeometryReader { geometry in
            let size = previewSize(in: geometry.size)
            ZStack {
                VizWorkspaceStyle.background
                PlayerSurface(player: model.player)
                    .frame(width: size.width, height: size.height)
                if !model.hasNonSDRVideo {
                    TimelineStillPreviewOverlay(preview: model.stillPreview, player: model.player, isPlaying: model.isPlaying)
                        .frame(width: size.width, height: size.height)
                }
                TimelineOverlayCanvas(model: model, selected: $selectedOverlay)
                    .frame(width: size.width, height: size.height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) { if !model.isPlaying { colorStatusBadge } }
            .overlay(alignment: .bottom) { if !model.isPlaying { seekFailureBadge } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private var playbackControls: some View {
        previewTransport
            .frame(height: 62)
            .padding(.horizontal, 12)
            .accessibilityElement(children: .contain)
    }
    private var timelineContent: some View {
        let laneWidth = max(1, model.timelineDuration * pointsPerSecond)
        return VStack(alignment: .leading, spacing: 5) {
            ForEach(visibleOverlays.filter { $0.captionGroup == nil }) { overlay in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8).fill(VizWorkspaceStyle.surface.opacity(0.42))
                    HStack(spacing: 0) {
                        Color.clear.frame(width: max(0, overlay.start.time.seconds * pointsPerSecond), height: 36)
                        TimelineOverlayTrack(overlay: overlay, sourceURL: model.overlayURL(for: overlay), pointsPerSecond: pointsPerSecond,
                            select: { focusOverlay(overlay) },
                            move: { delta in await model.shiftOverlayTime(overlay.id, delta: delta) },
                            trim: { start, delta in await model.trimOverlayTime(overlay.id, startEdge: start, delta: delta) })
                    }
                }.frame(width: laneWidth, height: 36)
            }
            ForEach(visibleCaptionTracks, id: \.0) { track in
                TimelineCaptionTrack(cues: track.1, pointsPerSecond: pointsPerSecond, width: laneWidth) { cue in focusOverlay(cue) }
            }
            ForEach(visibleAudioTracks) { audio in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8).fill(VizWorkspaceStyle.surface.opacity(0.42))
                    HStack(spacing: 0) {
                        Color.clear.frame(width: max(0, audio.timelineStart.time.seconds * pointsPerSecond), height: 36)
                        TimelineAudioView(audio: audio, pointsPerSecond: pointsPerSecond, timelineDuration: model.timelineDuration,
                                          selected: selectedAudio == audio.id,
                                          select: { selectedOverlay = nil; model.selected = nil; selectedAudio = audio.id }, move: { delta in
                            await model.moveAudio(audio.id, delta: delta)
                            revealAudioEndIfNeeded(audio.id)
                        }, trim: { start, delta in await model.trimAudio(audio.id, startEdge: start, delta: delta) })
                    }
                }.frame(width: laneWidth, height: 36)
            }
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8).fill(VizWorkspaceStyle.surface.opacity(0.30))
                HStack(spacing: 0) {
                    ForEach(Array(model.project.clips.enumerated()), id: \.element.id) { index, clip in
                        TimelineClipView(clip: clip, sourceURL: model.mediaURL(for: clip), index: index,
                            width: max(1, clip.timelineDuration.seconds * pointsPerSecond),
                            selected: model.selected == clip.id,
                            select: { selectedOverlay = nil; selectedAudio = nil; model.selected = clip.id; model.focusSelectedClip() },
                            reorder: { id in Task { await model.reorder(id, before: clip.id) } },
                            trim: { start, delta in await model.trim(clip.id, startEdge: start, delta: delta) })
                    }
                    PhotosPicker(selection: $photoSelection, maxSelectionCount: 10, selectionBehavior: .ordered,
                                 matching: .any(of: [.videos, .images])) {
                        VizIcon.add.image.resizable().scaledToFit().frame(width: 18, height: 18)
                            .foregroundStyle(.black).frame(width: 36, height: 36)
                            .background(.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .padding(.leading, 8).frame(width: 44, height: 41, alignment: .leading)
                    .accessibilityLabel("Add photos or videos after the final clip")
                    .accessibilityIdentifier("timeline.addMediaTrack")
                }
            }.frame(width: laneWidth + 44, height: 41)
        }
    }
    private var timelineViewport: some View {
        CenteredTimelineViewport(time: model.playhead, duration: model.timelineDuration,
                                 pointsPerSecond: pointsPerSecond,
                                 contentHeight: CGFloat(41 + visibleTimelineLayerCount * 41),
                                 allowsVerticalScroll: showingAllTracks && layerCount > 2,
                                 onSeek: model.seek, onZoom: { pointsPerSecond = $0 }, onTrackingChanged: model.setScrubbing,
                                 onViewportWidth: { timelineViewportWidth = $0 },
                                 onBlankTap: { selectedOverlay = nil; selectedAudio = nil; model.selected = nil },
                                 contentTrailingWidth: 44) { timelineContent }
            .frame(height: visibleTimelineHeight)
            .padding(.horizontal, -12)
            .overlay { TimelineCenterPlayhead().frame(height: visibleTimelineHeight).allowsHitTesting(false) }
    }
    private var layerExpansionControl: some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) { showingAllTracks.toggle() }
        } label: {
            Label(showingAllTracks ? "Layers" : "Layers", systemImage: showingAllTracks ? "square.3.layers.3d" : "square.3.layers.3d")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .frame(height: 50).padding(.horizontal, 8)
        }
        .accessibilityLabel(showingAllTracks ? "Hide layers" : "Show layers")
        .accessibilityValue("\(layerCount) supporting layers")
        .accessibilityIdentifier("timeline.layers.toggle")
    }
    @ViewBuilder private var editorWorkspace: some View {
        ZStack(alignment: .bottom) {
            editorPreview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    if model.isPlaying { model.player.pause(); withAnimation(.easeOut(duration: 0.28)) { chromeVisible = true } }
                    else if !chromeVisible { withAnimation(.easeOut(duration: 0.28)) { chromeVisible = true } }
                }
                .accessibilityHint("Tap to show controls or pause playback")
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                playbackControls
                if model.exporting {
                    if model.exportInFlight { Text("Exporting…").accessibilityIdentifier("timeline.export.active") }
                    Button("Cancel timeline export") { model.cancelExport() }.accessibilityIdentifier("timeline.export.cancel")
                }
                if let output = model.output { ShareLink("Share timeline export", item: output) }
                editorBottomToolbar
            }
            .padding(.bottom, 4)
            .opacity(chromeVisible && !model.isPlaying ? 1 : 0)
            .offset(y: chromeVisible && !model.isPlaying ? 0 : 18)
            .allowsHitTesting(chromeVisible && !model.isPlaying)
            .animation(.easeOut(duration: 0.28), value: chromeVisible)
            .animation(.easeOut(duration: 0.28), value: model.isPlaying)

            if showingAllTracks && !model.isPlaying {
                VStack(spacing: 10) {
                    HStack {
                        Text("LAYERS").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1.2).foregroundStyle(.secondary)
                        Spacer()
                        Button { addTextOverlay() } label: { Label("Text", systemImage: "textformat").font(.system(size: 11, weight: .medium)) }
                            .accessibilityIdentifier("timeline.overlay.addText")
                        Menu {
                            Button("Image or sticker", systemImage: "photo") { pickingOverlay = true }
                            Button("Text layer", systemImage: "textformat") { addTextOverlay() }
                        } label: { Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).frame(width: 32, height: 30) }
                            .accessibilityLabel("Add overlay")
                        Button { showingCaptionPanel = true } label: { Label("Captions", systemImage: "captions.bubble").font(.system(size: 11, weight: .medium)) }
                            .disabled(model.busy || captionBusy)
                            .accessibilityIdentifier("timeline.captions")
                        Button { withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { showingAllTracks = false } } label: {
                            Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).frame(width: 34, height: 30)
                        }.accessibilityLabel("Hide layers")
                    }
                    timelineViewport
                }
                .padding(10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.1), lineWidth: 0.8))
                .padding(.horizontal, 4)
                .padding(.bottom, 70)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: model.isPlaying) { _, playing in
            withAnimation(.easeOut(duration: 0.34)) { chromeVisible = !playing }
        }
    }
    private var emptyEditor: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "film.stack").font(.system(size: 38, weight: .light)).foregroundStyle(.secondary)
            Text("Your edit starts here").font(.title3.weight(.semibold))
            PhotosPicker(selection: $photoSelection, maxSelectionCount: 10, selectionBehavior: .ordered,
                         matching: .any(of: [.videos, .images])) {
                Label("Add photos or videos", systemImage: "plus")
                    .font(.headline).foregroundStyle(.black).padding(.horizontal, 18).frame(height: 48)
                    .background(VizWorkspaceStyle.accent, in: Capsule())
                    .vizLiquidGlass(in: Capsule())
            }.accessibilityIdentifier("timeline.photos")
            Spacer()
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var editorHeader: some View {
        ZStack {
            HStack {
                Button { dismiss() } label: {
                    Image("LUCBack").resizable().scaledToFit().frame(width: 17, height: 17)
                        .foregroundStyle(.primary).frame(width: 42, height: 42).vizLiquidGlass(in: Circle())
                }.accessibilityLabel("Back to Projects")
                Spacer(minLength: 8)
                if !model.project.clips.isEmpty {
                    exportSettingsButton
                }
            }
            if !model.project.clips.isEmpty {
                HStack(spacing: 10) {
                    Button { Task { await model.undo() } } label: {
                        VizIcon.undo.image.resizable().scaledToFit().frame(width: 18, height: 18)
                            .foregroundStyle(model.canUndo && !model.busy ? .primary : .tertiary)
                            .frame(width: 42, height: 42).vizLiquidGlass(in: Circle())
                    }
                    .disabled(!model.canUndo || model.busy).accessibilityLabel("Undo")
                    Button { Task { await model.redo() } } label: {
                        VizIcon.redo.image.resizable().scaledToFit().frame(width: 18, height: 18)
                            .foregroundStyle(model.canRedo && !model.busy ? .primary : .tertiary)
                            .frame(width: 42, height: 42).vizLiquidGlass(in: Circle())
                    }
                    .disabled(!model.canRedo || model.busy).accessibilityLabel("Redo")
                }
            }
        }
        .frame(height: 44)
    }

    private var exportSettingsButton: some View {
        Button { showingExportPopover = true } label: {
            HStack(spacing: 6) {
                Text(resolutionLabel).font(.system(size: 12, weight: .semibold, design: .rounded))
                Image("LUCArrowUp").resizable().scaledToFit().frame(width: 17, height: 17)
            }
            .foregroundStyle(VizWorkspaceStyle.accent).padding(.horizontal, 12)
            .frame(height: 42).vizLiquidGlass(in: Capsule()).contentShape(Capsule())
        }
        .disabled(model.busy)
        .accessibilityLabel("Export and output settings")
        .sheet(isPresented: $showingExportPopover) {
            ExportSettingsSheet(
                resolution: resolutionLabel,
                frameRate: model.outputFrameRate,
                canExport: !model.busy,
                canChangeResolution: !model.busy && !model.hasNonSDRVideo,
                setResolution: { model.setOutputResolution(longSide: $0) },
                setFrameRate: { model.setOutputFrameRate($0) },
                export: { showingExportPopover = false; Task { await model.export() } }
            )
            .presentationDetents([.height(316)])
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(24)
            .presentationBackground(.regularMaterial)
        }
    }

    private var previewTransport: some View {
        HStack(spacing: 0) {
            Button {
                exactSeekText = String(format: "%.3f", model.playhead); showingTimelineZoom = true
            } label: {
                Text(timeLabel(model.playhead)).font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .accessibilityIdentifier("timeline.time")
            .accessibilityLabel("Current time \(timeLabel(model.playhead)). Tap to enter a time.")
            .popover(isPresented: $showingTimelineZoom) {
                VStack(spacing: 12) {
                    Text("Timeline zoom").font(.headline)
                    Slider(value: $pointsPerSecond, in: 25...100).accessibilityLabel("Timeline zoom").accessibilityIdentifier("timeline.zoom")
                    TextField("Go to time in seconds", text: $exactSeekText).keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("timeline.seek.exact")
                    Button("Go") {
                        guard let seconds = Double(exactSeekText.replacingOccurrences(of: ",", with: ".")), seconds.isFinite,
                              (0...model.timelineDuration).contains(seconds) else { return }
                        showingTimelineZoom = false; model.seek(seconds)
                    }
                    Button("Done") { showingTimelineZoom = false }.accessibilityIdentifier("timeline.zoom.done")
                }.padding().frame(width: 250).presentationCompactAdaptation(.popover)
            }
            Button { model.isPlaying ? model.player.pause() : model.player.play() } label: {
                (model.isPlaying ? VizIcon.pause : VizIcon.play).image.resizable().scaledToFit()
                    .frame(width: 25, height: 25).padding(.leading, 3)
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Circle().fill(.white.opacity(0.12)).vizLiquidGlass(in: Circle()))
                    .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
            }
            .buttonStyle(VizPressStyle())
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            .accessibilityIdentifier("timeline.playback.toggle")
            Text(timeLabel(model.timelineDuration)).font(.system(size: 13, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel("Total duration \(timeLabel(model.timelineDuration))")
        }
        .padding(.horizontal, 14).padding(.vertical, 4)
        .background(Capsule().fill(.ultraThinMaterial).vizLiquidGlass(in: Capsule()))
        .overlay(Capsule().strokeBorder(.white.opacity(0.11), lineWidth: 0.8))
        .frame(maxWidth: 300)
        .accessibilityValue(String(format: "%.3f seconds", model.playhead))
    }

    private func timeLabel(_ seconds: Double) -> String {
        let safe = max(0, Int(seconds.isFinite ? seconds : 0))
        return String(format: "%d:%02d", safe / 60, safe % 60)
    }

    @MainActor private func beginPhotosImport(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty, !photosImporting else { return }
        model.error = nil
        photosImporting = true
        photoImportTask = Task {
            defer { photosImporting = false; photoSelection = []; photoImportTask = nil }
            for item in items {
                guard !Task.isCancelled else { break }
                do {
                    if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                        guard let transfer = try await item.loadTransferable(type: PhotosVideoTransfer.self) else {
                            model.error = "This Photos video is unavailable or unsupported."; break
                        }
                        defer { try? FileManager.default.removeItem(at: transfer.url) }
                        try Task.checkCancellation()
                        await model.add(.success(transfer.url), audio: false, adoptStagedFile: true)
                    } else {
                        guard let transfer = try await item.loadTransferable(type: PhotosImageTransfer.self) else {
                            model.error = "This Photos image is unavailable or unsupported."; break
                        }
                        defer { try? FileManager.default.removeItem(at: transfer.url) }
                        try Task.checkCancellation()
                        await model.addPhoto(transfer.url)
                    }
                    if model.error != nil { break }
                } catch is CancellationError { break }
                catch { model.error = "Could not import this Photos item: \(error.localizedDescription)"; break }
            }
        }
    }

    @MainActor private func importFiles(_ urls: [URL]) async {
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let type = UTType(filenameExtension: url.pathExtension) else {
                model.error = "This file type is not supported."
                return
            }
            if type.conforms(to: .image) {
                await model.addPhoto(url)
            } else if type.conforms(to: .movie) || type.conforms(to: .video) {
                await model.add(.success(url), audio: false)
            } else {
                model.error = "Choose a photo or video file."
                return
            }
            if model.error != nil { return }
        }
    }

    /// Keep an edited audio edge reachable without moving the playhead when it
    /// already fits inside the current viewport.
    private func revealAudioEndIfNeeded(_ id: UUID) {
        guard timelineViewportWidth > 72, pointsPerSecond > 0,
              let audio = model.project.audio.first(where: { $0.id == id }) else { return }
        let end = audio.timelineStart.time.seconds + audio.duration.time.seconds
        let visibleHalf = Double(timelineViewportWidth / 2 - 36) / pointsPerSecond
        if end > model.playhead + visibleHalf { model.seek(end - visibleHalf) }
    }
    private func focusOverlay(_ overlay: ProjectOverlay) {
        let start = overlay.start.time.seconds
        let inset = min(0.05, max(0, overlay.duration.time.seconds / 2))
        model.seek(min(model.timelineDuration, start + inset))
        selectedAudio = nil
        model.selected = nil
        selectedOverlay = overlay.id
    }
    private func addTextOverlay() {
        guard model.timelineDuration > 0.1 else { return }
        let start = min(model.playhead, max(0, model.timelineDuration - 0.1))
        let layer = ProjectOverlay(id: UUID(), content: .text, value: "Your text",
            start: ProjectTime(CMTime(seconds: start, preferredTimescale: 60000)),
            duration: ProjectTime(CMTime(seconds: min(3, model.timelineDuration - start), preferredTimescale: 60000)),
            x: 0.5, y: 0.5, width: 0.55, font: "system", weight: "semibold", color: "white", alignment: "center")
        Task {
            await model.setOverlay(layer)
            selectedOverlay = layer.id
            editingOverlay = layer
            showingAllTracks = true
        }
    }
    @MainActor private func processInitialImports() async {
        while model.busy && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(60)) }
        guard !Task.isCancelled else { return }
        let photos: [PhotosPickerItem] = initialSelection
        let files: [URL] = initialFileURLs
        if !photos.isEmpty { beginPhotosImport(photos) }
        if !files.isEmpty { await importFiles(files) }
    }
#if DEBUG
    @MainActor private func runVisualReviewScenario() async {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-VizVisualReviewState"), arguments.indices.contains(index + 1) else { return }
        let state = arguments[index + 1]
        while (model.busy || model.project.clips.isEmpty) && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)) }
        guard !Task.isCancelled, let clip = model.project.clips.first else { return }
        switch state {
        case "selected", "filters", "filtersSelected", "adjust":
            model.selected = clip.id
            if state == "filters" { showingFilterPicker = true }
            if state == "filtersSelected" { await model.setFilter(clip.id, filter: .saigonChrome, intensity: 0.72); showingFilterPicker = true }
            if state == "adjust" { adjusting = true }
        case "default": showingExportPopover = false; model.seek(min(0.05, model.timelineDuration))
        case "text", "textPanel":
            guard let overlay = model.project.overlays?.first(where: { $0.content == .text }) else { return }
            showingAllTracks = true
            model.seek(min(model.timelineDuration, overlay.start.time.seconds + min(0.05, overlay.duration.time.seconds / 2)))
            selectedOverlay = overlay.id
            if state == "textPanel" { editingOverlay = overlay }
        case "audio": showingAllTracks = true; selectedAudio = model.project.audio.first?.id
        case "layers": showingAllTracks = true
        case "addDemoAudio":
            let audioURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("viz-review-audio.wav")
            guard FileManager.default.fileExists(atPath: audioURL.path) else { return }
            await model.add(.success(audioURL), audio: true); showingAllTracks = true; selectedAudio = model.project.audio.last?.id
        case "export": showingExportPopover = true
        default: break
        }
    }
    @MainActor private func runTimelineFixture() async {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-Viz60TimelineFixture") else { return }
        while model.busy && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)) }
        guard !Task.isCancelled, model.project.clips.isEmpty else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var first = (arguments.contains("-Viz60SeekStress") || arguments.contains("-Viz60TouchSeekFixture")) ? "timeline-stress.mp4" : (arguments.contains("-Viz60MixedTimelineFixture") ? "timeline-portrait.mp4" : "timeline-a.mp4")
        if let index = arguments.firstIndex(of: "-Viz60TimelineFirstFixture"), arguments.indices.contains(index + 1) { first = arguments[index + 1] }
        let fixtures: [URL] = [first, "timeline-b.mp4", "timeline-audio.wav"].map { docs.appendingPathComponent($0) }
        guard fixtures.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else { model.error = "Test fixture is missing; no project was created."; return }
        await model.add(.success(fixtures[0]), audio: false)
        await model.add(.success(fixtures[1]), audio: false)
        await model.add(.success(fixtures[2]), audio: true)
        if arguments.contains("-Viz60SeekStress") { await model.runSeekStress() }
    }
#endif
    private func startCaptionGeneration(target: String?) {
        guard !captionBusy, let asset = model.player.currentItem?.asset else { return }
        captionBusy = true; captionProgress = 0.04
        Task {
            do {
                let transcript = try await CaptionTranscription.generate(asset: asset) { progress in
                    Task { @MainActor in captionProgress = progress }
                }
                let group = UUID()
                await model.setCaptionCues(transcript.cues, group: group)
                pendingCaptionGroup = group
                showingAllTracks = true
                if let target, target != transcript.sourceLanguage {
                    pendingCaptionCues = transcript.cues
                    let sourceLanguage = transcript.sourceLanguage == "und" ? nil : Locale.Language(identifier: transcript.sourceLanguage)
                    let targetLanguage = Locale.Language(identifier: target)
                    if #available(iOS 26.4, *) {
                        captionTranslationConfiguration = TranslationSession.Configuration(
                            source: sourceLanguage, target: targetLanguage, preferredStrategy: .highFidelity)
                    } else {
                        captionTranslationConfiguration = TranslationSession.Configuration(source: sourceLanguage, target: targetLanguage)
                    }
                } else { captionBusy = false }
            } catch {
                captionBusy = false
                model.error = "Caption generation failed: \(error.localizedDescription)"
            }
        }
    }
    private var editorBottomToolbar: some View {
        GeometryReader { geometry in
            let evenlySpacedCount = toolbarEvenSpacingCount
            let cellWidth = evenlySpacedCount > 0 ? geometry.size.width / CGFloat(evenlySpacedCount) : 58
            ScrollViewReader { toolbarProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: 1, height: 1).id("toolbar-leading")
                    if hasContextualSelection {
                        Button {
                            model.selected = nil
                            selectedAudio = nil
                            selectedOverlay = nil
                        } label: {
                            Image("LUCBack").resizable().scaledToFit().frame(width: 17, height: 17)
                                .frame(width: cellWidth, height: 56).contentShape(Rectangle())
                        }
                        .accessibilityLabel("Back to common editing tools")
                        .accessibilityIdentifier("timeline.context.back")
                    }
                    if !hasContextualSelection {
                        layerExpansionControl
                        Menu {
                            Button { pickingAudio = true } label: { Label("Add audio file", systemImage: "folder") }
                        } label: { VizToolLabel(title: "Audio", icon: .audio) }
                            .disabled(model.busy || photosImporting || model.project.clips.isEmpty).accessibilityIdentifier("timeline.addAudio")
                        Button { showingStickerKeyboard = true } label: { Label("Sticker", systemImage: "face.smiling") }
                            .disabled(model.busy || model.hasNonSDRMedia).accessibilityIdentifier("timeline.tool.sticker")
                        Button { showingVoiceRecorder = true } label: { VizToolLabel(title: "Voice", icon: .audio) }
                            .disabled(model.busy || model.project.clips.isEmpty).accessibilityIdentifier("timeline.tool.voice")
                    }
                if let selected = model.project.clips.first(where: { $0.id == model.selected }) {
                        if selected.originalImage != nil {
                            Menu {
                                Button("Shorten by 0.5 s") { Task { await model.changePhotoDuration(selected.id, delta: -0.5) } }
                                    .disabled(model.busy || selected.duration.time.seconds <= 0.5)
                                Button("Lengthen by 0.5 s") { Task { await model.changePhotoDuration(selected.id, delta: 0.5) } }
                                    .disabled(model.busy)
                            } label: { VizToolLabel(title: "Duration", icon: .duration) }
                                .accessibilityIdentifier("timeline.photo.duration")
                            Button { model.player.pause(); model.focusSelectedClip(); framingClip = selected } label: { VizToolLabel(title: "Frame", icon: .frame) }
                                .disabled(model.busy).accessibilityIdentifier("timeline.frame")
                            if !model.hasNonSDRMedia {
                                Button { showingFilterPicker = true } label: { VizToolLabel(title: "Filters", icon: .aperture) }
                                    .disabled(model.busy).accessibilityIdentifier("timeline.filters")
                                Button { model.focusSelectedClip(); adjusting = true } label: { VizToolLabel(title: "Adjust", icon: .adjust) }
                                    .disabled(model.busy).accessibilityIdentifier("timeline.adjust")
                            }
                            Button { Task { await model.move(selected.id, by: -1) } } label: { VizToolLabel(title: "Earlier", icon: .earlier) }
                                .disabled(!model.canMoveEarlier || model.busy).accessibilityLabel("Move clip earlier")
                            Button { Task { await model.move(selected.id, by: 1) } } label: { VizToolLabel(title: "Later", icon: .later) }
                                .disabled(!model.canMoveLater || model.busy).accessibilityLabel("Move clip later")
                        } else {
                            Button { editingSourceAudio = selected } label: { VizToolLabel(title: "Volume", icon: .volume) }
                                .disabled(model.busy).accessibilityLabel("Adjust clip volume").accessibilityIdentifier("timeline.sourceAudio.mix")
                            Button { Task { await model.splitSelected() } } label: { VizToolLabel(title: "Trim", icon: .trim) }
                                .disabled(!model.canSplit || model.busy).accessibilityIdentifier("timeline.tool.trim")
                            Button { speedClip = selected } label: { VizToolLabel(title: "Speed", icon: .speed) }.disabled(model.busy).accessibilityIdentifier("timeline.speed")
                            if !model.hasNonSDRVideo {
                                Button { transitionClip = selected } label: { VizToolLabel(title: "Fade", icon: .transition) }
                                    .disabled(model.busy).accessibilityLabel("Clip edge fade").accessibilityIdentifier("timeline.transition")
                            }
                            Button { model.player.pause(); model.focusSelectedClip(); framingClip = selected } label: { VizToolLabel(title: "Frame", icon: .frame) }.disabled(model.busy).accessibilityIdentifier("timeline.frame")
                            if !model.hasNonSDRMedia {
                                Button { showingFilterPicker = true } label: { VizToolLabel(title: "Filters", icon: .aperture) }.disabled(model.busy).accessibilityIdentifier("timeline.filters")
                                Button { model.focusSelectedClip(); adjusting = true } label: { VizToolLabel(title: "Adjust", icon: .adjust) }.disabled(model.busy).accessibilityIdentifier("timeline.adjust")
                            }
                            Button { Task { await model.move(selected.id, by: -1) } } label: { VizToolLabel(title: "Earlier", icon: .earlier) }
                                .disabled(!model.canMoveEarlier || model.busy).accessibilityLabel("Move clip earlier")
                            Button { Task { await model.move(selected.id, by: 1) } } label: { VizToolLabel(title: "Later", icon: .later) }
                                .disabled(!model.canMoveLater || model.busy).accessibilityLabel("Move clip later")
                            Button { Task { await model.duplicateSelected() } } label: { VizToolLabel(title: "Duplicate", icon: .duplicate) }
                                .disabled(model.busy).accessibilityLabel("Duplicate clip")
                        }
                        Button { Task { await model.deleteSelected() } } label: { VizToolLabel(title: "Delete", icon: .delete) }
                            .disabled(model.project.clips.count < 2 || model.busy)
                    }
                    if let id = selectedOverlay, let layer = model.project.overlays?.first(where: { $0.id == id }) {
                        Button { editingOverlay = layer } label: { VizToolLabel(title: "Edit", icon: .adjust) }.accessibilityLabel("Edit overlay")
                        Button {
                            var updated = layer
                            updated.visible = !(layer.visible ?? true)
                            Task { await model.setOverlay(updated) }
                        } label: { VizToolLabel(title: (layer.visible ?? true) ? "Hide" : "Show", icon: .layers) }
                            .disabled(model.busy).accessibilityLabel((layer.visible ?? true) ? "Hide overlay" : "Show overlay")
                        Button { Task { await model.moveOverlay(id, by: -1) } } label: { VizToolLabel(title: "Behind", icon: .earlier) }
                            .disabled(model.busy).accessibilityLabel("Move overlay backward")
                        Button { Task { await model.moveOverlay(id, by: 1) } } label: { VizToolLabel(title: "Forward", icon: .later) }
                            .disabled(model.busy).accessibilityLabel("Move overlay forward")
                        Button { Task { await model.duplicateOverlay(id) } } label: { VizToolLabel(title: "Duplicate", icon: .duplicate) }.disabled(model.busy).accessibilityLabel("Duplicate overlay")
                        Button(role: .destructive) { overlayToDelete = layer } label: { VizToolLabel(title: "Delete", icon: .delete) }.disabled(model.busy).accessibilityLabel("Delete overlay")
                    }
                    if let id = selectedAudio, let audio = model.project.audio.first(where: { $0.id == id }) {
                        Button { editingAudio = audio } label: { VizToolLabel(title: "Mix", icon: .adjust) }
                            .disabled(model.busy).accessibilityLabel("Edit selected audio").accessibilityIdentifier("timeline.audio.edit")
                        Button {
                            var mix = audio.mix ?? AudioClipMix()
                            mix.muted.toggle()
                            Task { await model.setAudioMix(id, mix: mix) }
                        } label: { VizToolLabel(title: (audio.mix?.muted ?? false) ? "Unmute" : "Mute", icon: (audio.mix?.muted ?? false) ? .volume : .mute) }
                            .disabled(model.busy).accessibilityIdentifier("timeline.audio.mute")
                        Button(role: .destructive) { audioToDelete = audio } label: { VizToolLabel(title: "Delete", icon: .delete) }
                            .disabled(model.busy).accessibilityLabel("Delete selected audio").accessibilityIdentifier("timeline.audio.delete")
                    }
                    if selectedOverlay != nil {
                        Button { selectedOverlay = nil } label: { VizToolLabel(title: "Deselect", icon: .done) }
                            .accessibilityLabel("Deselect overlay").accessibilityIdentifier("overlay.canvas.deselect")
                    }
                }
                .labelStyle(ContextToolLabelStyle()).buttonStyle(ContextToolStyle())
                .environment(\.contextToolWidth, cellWidth)
                .scrollTargetLayout()
            }
            .defaultScrollAnchor(.leading)
            .scrollTargetBehavior(.viewAligned)
            .accessibilityIdentifier("timeline.contextTools")
            .accessibilityHint("Scroll horizontally for more editing tools.")
            .task {
                await Task.yield()
                toolbarProxy.scrollTo("toolbar-leading", anchor: .leading)
            }
            .onChange(of: hasContextualSelection) { _, _ in
                toolbarProxy.scrollTo("toolbar-leading", anchor: .leading)
            }
            }
        }
        .frame(height: 56).frame(maxWidth: .infinity)
        .background { Capsule().fill(.ultraThinMaterial).vizLiquidGlass(in: Capsule()) }
        .padding(.horizontal, 6)
    }

    private var toolbarEvenSpacingCount: Int {
        if !hasContextualSelection { return 4 }
        if selectedStillClip { return model.hasNonSDRMedia ? 6 : 8 }
        if selectedAudio != nil { return 4 }
        if selectedOverlay != nil { return 8 }
        if model.selected != nil { return model.hasNonSDRMedia ? 8 : 12 }
        return 5
    }

    private var editorWorkspacePresentations: some View {
        editorWorkspace
            .sheet(isPresented: $showingStickerKeyboard) {
                SystemStickerPickerSheet { image in
                    guard let bytes = image.pngData() else { return }
                    let url = FileManager.default.temporaryDirectory.appendingPathComponent("viz-sticker-\(UUID().uuidString).png")
                    do {
                        try bytes.write(to: url)
                        Task {
                            await model.importOverlay(.success(url))
                            try? FileManager.default.removeItem(at: url)
                            if let overlay = model.project.overlays?.last { focusOverlay(overlay) }
                        }
                        showingStickerKeyboard = false
                    } catch { model.error = error.localizedDescription }
                } onEmoji: { emoji in
                    let remaining = max(0.1, model.timelineDuration - model.playhead)
                    let layer = ProjectOverlay(id: UUID(), content: .text, value: emoji,
                        start: ProjectTime(CMTime(seconds: model.playhead, preferredTimescale: 60000)),
                        duration: ProjectTime(CMTime(seconds: min(3, remaining), preferredTimescale: 60000)),
                        x: 0.5, y: 0.5, width: 0.32, font: "system", weight: "regular", color: "white", alignment: "center")
                    Task { await model.setOverlay(layer); selectedOverlay = layer.id; showingStickerKeyboard = false }
                }
                .presentationDetents([.medium, .large]).presentationBackground(.ultraThinMaterial).presentationCornerRadius(28)
            }
            .sheet(isPresented: $showingCaptionPanel) {
                CaptionGenerationSheet(isGenerating: captionBusy, progress: captionProgress) { target in
                    showingCaptionPanel = false
                    startCaptionGeneration(target: target)
                }
                .presentationDetents([.height(420)]).presentationBackground(.ultraThinMaterial)
                    .presentationDragIndicator(.hidden).presentationCornerRadius(28)
            }
            .translationTask(captionTranslationConfiguration) { session in
                guard let cues = pendingCaptionCues, let group = pendingCaptionGroup else { return }
                do {
                    let requests = cues.map { TranslationSession.Request(sourceText: $0.text, clientIdentifier: $0.id.uuidString) }
                    var values: [UUID: String] = [:]
                    for batchStart in stride(from: 0, to: requests.count, by: 24) {
                        let batch = Array(requests[batchStart..<min(batchStart + 24, requests.count)])
                        let translated = try await session.translations(from: batch)
                        for response in translated {
                            if let key = response.clientIdentifier.flatMap(UUID.init(uuidString:)) { values[key] = response.targetText }
                        }
                    }
                    await model.setCaptionCues(cues, group: group, translatedText: values)
                } catch {
                    model.error = "Subtitles were added, but translation could not finish: \(error.localizedDescription)"
                }
                pendingCaptionCues = nil; pendingCaptionGroup = nil
                captionTranslationConfiguration = nil; captionBusy = false
            }
        .sheet(item: $editingAudio) { audio in
            AudioMixSheet(duration: audio.duration.time.seconds, mix: audio.mix) { mix in Task { await model.setAudioMix(audio.id, mix: mix) } }
        }
        .sheet(isPresented: $showingVoiceRecorder) {
            VoiceRecordingSheet(maxDuration: max(0.5, model.timelineDuration - model.playhead)) { url in
                Task { await model.add(.success(url), audio: true, audioStart: model.playhead) }
            }
            .presentationDetents([.height(320)])
            .presentationBackground(.ultraThinMaterial)
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(30)
        }
        .sheet(item: $framingClip) { clip in
            ClipFramingSheet(clip: clip, player: model.player, previewState: model.stillPreview,
                             isPlaying: model.isPlaying, canvas: model.project.canvas?.size,
                             preview: { model.previewFraming(clip.id, $0) },
                             cancel: { model.discardFramingDraft(clip.id) },
                             apply: { framing in Task { await model.setFraming(clip.id, framing) } })
        }
        .sheet(item: $speedClip) { clip in
            ClipSpeedSheet(clip: clip) { speed in Task { await model.setSpeed(clip.id, speed) } }
                .presentationDetents([.height(250)])
                .presentationBackground(.ultraThinMaterial)
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(28)
        }
        .sheet(item: $transitionClip) { clip in
            TransitionSheet(duration: clip.transitionDuration ?? 0) { duration in
                Task { await model.setTransitionDuration(clip.id, duration: duration) }
            }
            .presentationDetents([.height(270)])
            .presentationBackground(.ultraThinMaterial)
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(28)
        }
        .sheet(item: $editingSourceAudio) { clip in
            AudioMixSheet(duration: clip.timelineDuration.seconds, mix: clip.sourceAudioMix) { mix in Task { await model.setSourceAudioMix(clip.id, mix: mix) } }
        }
        .sheet(item: $editingOverlay) { overlay in
            VisualOverlaySheet(overlay: overlay, timelineDuration: model.timelineDuration,
                player: model.player, previewState: model.stillPreview, isPlaying: model.isPlaying,
                canvas: model.project.canvas?.size,
                apply: { value in Task { await model.setOverlay(value) } },
                preview: { model.previewOverlayDraft($0) },
                cancel: { model.discardOverlayDraft() })
                // Keep the canvas visible above the keyboard while editing text.
                .presentationDetents([.height(270)])
                .presentationBackgroundInteraction(.enabled)
                .presentationBackground(.ultraThinMaterial)
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(30)
        }
        .sheet(isPresented: $adjusting) {
            if let clip = model.project.clips.first(where: { $0.id == model.selected }) {
                ClipAdjustmentsSheet(clip: clip, sourceURL: model.mediaURL(for: clip), player: model.player, previewState: model.stillPreview,
                    isPlaying: model.isPlaying, canvas: model.project.canvas?.size,
                    preview: { model.previewAdjustments(clip.id, $0) },
                    cancel: { model.discardAdjustmentDraft(clip.id) },
                    apply: { values, all in Task { await model.setAdjustments(clip.id, values, applyToAll: all) } })
                    .presentationDetents([.height(354)])
                    .presentationBackgroundInteraction(.enabled)
                    .presentationBackground(.ultraThinMaterial)
                    .presentationDragIndicator(.hidden)
                    .presentationCornerRadius(30)
            }
        }
        .sheet(isPresented: $showingFilterPicker) {
            if let clip = model.project.clips.first(where: { $0.id == model.selected }) {
                VizApplyLooksSheet(
                    sourceURL: model.mediaURL(for: clip),
                    sourceTime: clip.originalImage == nil ? clip.start.time : .zero,
                    initialFilterName: clip.filterName,
                    initialIntensity: clip.filterIntensity ?? 1
                ) { filter, intensity, all in
                    Task { await model.setFilter(clip.id, filter: filter, intensity: intensity, applyToAll: all) }
                }
                .presentationDetents([.height(420)])
                .presentationBackground(.ultraThinMaterial)
                .presentationBackgroundInteraction(.enabled)
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(30)
            } else {
                Text("Select a clip to apply a filter.").padding()
            }
        }
        .fileImporter(isPresented: $pickingVideo, allowedContentTypes: [.movie, .video, .audiovisualContent], allowsMultipleSelection: true) { result in
            Task { await importFiles((try? result.get()) ?? []) }
        }
        .fileImporter(isPresented: $pickingAudio, allowedContentTypes: [.audio]) { result in Task { await model.add(result, audio: true) } }
        .fileImporter(isPresented: $pickingOverlay, allowedContentTypes: [.image]) { result in Task { await model.importOverlay(result) } }
        .alert("Unable to continue", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) { Button("OK") { model.error = nil } } message: { Text(model.error ?? "") }
    }

    var body: some View {
        VStack(spacing: 0) {
            editorHeader.padding(.top, 1).opacity(model.isPlaying || !chromeVisible ? 0 : 1)
                .allowsHitTesting(!model.isPlaying && chromeVisible)
                .animation(.easeOut(duration: 0.28), value: model.isPlaying)
                .animation(.easeOut(duration: 0.28), value: chromeVisible)
            Group { if model.project.clips.isEmpty { emptyEditor } else { editorWorkspacePresentations } }
                .frame(maxHeight: .infinity, alignment: .top)
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-Viz60SeekStress") {
                Text(model.seekStressStatus).accessibilityIdentifier("timeline.seekStress")
            }
#endif
        }
        .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topTrailing) {
            if photosImporting {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Importing").font(.system(size: 11, weight: .medium))
                    Button("Cancel") { photoImportTask?.cancel() }
                        .font(.system(size: 11, weight: .semibold))
                }
                .padding(.horizontal, 11).padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule()).vizLiquidGlass(in: Capsule())
                .padding(.top, 48).padding(.trailing, 14)
            } else if captionBusy {
                HStack(spacing: 8) {
                    ProgressView(value: captionProgress).frame(width: 26)
                    Text("Creating captions").font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 11).padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule()).vizLiquidGlass(in: Capsule())
                .padding(.top, 48).padding(.trailing, 14)
            } else if model.busy {
                ProgressView().controlSize(.small)
                    .padding(8).background(VizWorkspaceStyle.surface, in: Circle())
                    .padding(.top, 46).padding(.trailing, 16)
            }
        }
        .background(VizWorkspaceStyle.background).tint(VizWorkspaceStyle.accent)
        .preferredColorScheme(.dark)
        .toolbar(.hidden, for: .tabBar)
        .toolbar(.hidden, for: .navigationBar)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
#if DEBUG
        .task { await runVisualReviewScenario() }
#endif
#if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.environment[Viz60Storage.testKey] != nil {
                VStack {
                    Text(model.project.id.uuidString).accessibilityIdentifier("timeline.test.projectID")
                    Text(selectedOverlay?.uuidString ?? "none").accessibilityIdentifier("timeline.test.selectedOverlay")
                }.font(.system(size: 1)).opacity(0.01).allowsHitTesting(false)
            }
        }
#endif
        .onChange(of: selectedOverlay) { _, selection in
            if selection != nil { selectedAudio = nil; model.selected = nil }
        }
        .onChange(of: model.project.audio) { _, clips in
            if let selectedAudio, !clips.contains(where: { $0.id == selectedAudio }) { self.selectedAudio = nil }
        }
        .onChange(of: model.project.overlays ?? []) { _, layers in
            if let selectedOverlay, !layers.contains(where: { $0.id == selectedOverlay }) { self.selectedOverlay = nil }
        }
        #if DEBUG
        .task { await runTimelineFixture() }
        #endif
        .onChange(of: photoSelection) { _, items in
            guard !items.isEmpty, !photosImporting else { return }
            beginPhotosImport(items)
        }
        .task { await processInitialImports() }
        .onDisappear { photoImportTask?.cancel() }
        .confirmationDialog("Delete overlay?", isPresented: overlayDeletePresentation,
            titleVisibility: .visible, presenting: overlayToDelete) { layer in
                Button("Delete overlay", role: .destructive) { Task { await model.removeOverlay(layer.id) } }
                Button("Cancel", role: .cancel) { overlayToDelete = nil }
            } message: { _ in Text("This can be undone.") }
        .confirmationDialog("Delete audio?", isPresented: audioDeletePresentation,
            titleVisibility: .visible, presenting: audioToDelete) { audio in
                Button("Delete audio", role: .destructive) { Task { await model.deleteAudio(audio.id) } }
                Button("Cancel", role: .cancel) { audioToDelete = nil }
            } message: { _ in Text("This can be undone.") }

    }
}

private struct VisualOverlaySheet: View {
    private enum Tab: String, CaseIterable { case text = "Text", font = "Font", color = "Color", style = "Style" }
    let timelineDuration: Double
    let player: AVPlayer
    @ObservedObject var previewState: TimelineStillPreview
    let isPlaying: Bool
    let canvas: CGSize?
    let apply: (ProjectOverlay) -> Void
    let preview: (ProjectOverlay) -> Void
    let cancel: () -> Void
    @State private var draft: ProjectOverlay
    @State private var start: Double
    @State private var length: Double
    @State private var committed = false
    @State private var tab = Tab.text
    @FocusState private var editingText: Bool
    @Environment(\.dismiss) private var dismiss
    init(overlay: ProjectOverlay, timelineDuration: Double, player: AVPlayer, previewState: TimelineStillPreview, isPlaying: Bool, canvas: CGSize?, apply: @escaping (ProjectOverlay) -> Void, preview: @escaping (ProjectOverlay) -> Void, cancel: @escaping () -> Void) {
        self.timelineDuration = timelineDuration; self.player = player; self.previewState = previewState; self.isPlaying = isPlaying; self.canvas = canvas
        self.apply = apply; self.preview = preview; self.cancel = cancel
        _draft = State(initialValue: overlay); _start = State(initialValue: overlay.start.time.seconds); _length = State(initialValue: overlay.duration.time.seconds)
    }
    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(.secondary.opacity(0.62)).frame(width: 36, height: 4)
                .padding(.top, 10).padding(.bottom, 4).accessibilityHidden(true)
            HStack(spacing: 8) {
                Button { dismiss() } label: { Image("LUCCancel").resizable().scaledToFit().frame(width: 16, height: 16).frame(width: 44, height: 44) }
                    .accessibilityLabel("Cancel text editing").accessibilityIdentifier("overlay.cancel")
                Spacer(minLength: 0)
                Text(draft.content == .text ? "Text" : "Overlay").font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
                Button {
                    draft.start = ProjectTime(CMTime(seconds: start, preferredTimescale: 60000))
                    draft.duration = ProjectTime(CMTime(seconds: min(length, timelineDuration - start), preferredTimescale: 60000))
                    committed = true; apply(draft); dismiss()
                } label: { Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 44, height: 44) }
                    .disabled(draft.content == .text && draft.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel("Apply text changes").accessibilityIdentifier("overlay.apply")
            }
            .padding(.horizontal, 12).frame(height: 44)
            HStack(spacing: 0) {
                ForEach(Tab.allCases, id: \.self) { item in
                    Button { tab = item; editingText = (item == .text) } label: {
                        VStack(spacing: 7) {
                            Text(item.rawValue).font(.system(size: 12, weight: tab == item ? .semibold : .medium, design: .rounded))
                                .foregroundStyle(tab == item ? .primary : .secondary)
                            Capsule().fill(tab == item ? VizWorkspaceStyle.accent : .clear).frame(height: 2)
                        }.frame(maxWidth: .infinity).contentShape(Rectangle())
                    }.buttonStyle(.plain).frame(height: 42).accessibilityAddTraits(tab == item ? .isSelected : [])
                }
            }.padding(.horizontal, 12)
            Rectangle().fill(.white.opacity(0.09)).frame(height: 1)
            Group {
                switch tab {
                case .text:
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Type something…", text: $draft.value, axis: .vertical)
                            .font(.system(size: 17, weight: .medium, design: .rounded))
                            .lineLimit(1...3).textFieldStyle(.plain).padding(12)
                            .background(VizWorkspaceStyle.surface, in: RoundedRectangle(cornerRadius: 12))
                            .focused($editingText).accessibilityIdentifier("overlay.text")
                        HStack {
                            Label("On canvas", systemImage: "move.3d")
                                .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                            Spacer()
                            Text("Drag text to position").font(.system(size: 11, design: .rounded)).foregroundStyle(.tertiary)
                        }
                    }.padding(20)
                case .font:
                    HStack(spacing: 10) {
                        fontChoice("System", key: "system", design: .default)
                        fontChoice("Serif", key: "serif", design: .serif)
                        fontChoice("Mono", key: "monospaced", design: .monospaced)
                    }.padding(.horizontal, 20).padding(.top, 17)
                case .color:
                    HStack(spacing: 18) {
                        ForEach(["white", "black", "red", "yellow", "blue"], id: \.self) { color in
                            Button { draft.color = color } label: {
                                Circle().fill(swatches[color] ?? .white).frame(width: 38, height: 38)
                                    .padding(4).overlay(Circle().stroke((draft.color ?? "white") == color ? VizWorkspaceStyle.accent : .clear, lineWidth: 2))
                            }.buttonStyle(.plain).accessibilityLabel("\(color.capitalized) text color")
                                .accessibilityAddTraits((draft.color ?? "white") == color ? .isSelected : [])
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 20)
                case .style:
                    VStack(spacing: 10) {
                        Picker("Weight", selection: Binding(get: { draft.weight ?? "semibold" }, set: { draft.weight = $0 })) {
                            Text("Regular").tag("regular"); Text("Semibold").tag("semibold"); Text("Bold").tag("bold")
                        }.pickerStyle(.segmented)
                        HStack {
                            ForEach(["left", "center", "right"], id: \.self) { value in
                                Button { draft.alignment = value } label: {
                                    Image(systemName: value == "left" ? "text.alignleft" : (value == "center" ? "text.aligncenter" : "text.alignright"))
                                        .font(.system(size: 15, weight: .medium)).frame(maxWidth: .infinity).frame(height: 42)
                                        .foregroundStyle((draft.alignment ?? "center") == value ? VizWorkspaceStyle.accent : .primary)
                                }.accessibilityLabel("Align text \(value)")
                            }
                        }
                        HStack { Text("Size").font(.system(size: 12, weight: .medium)); Slider(value: Binding(get: { draft.textScale ?? 1 }, set: { draft.textScale = $0 }), in: 0.5...2) }
                    }.padding(.horizontal, 20).padding(.top, 13)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            if editingText {
                HStack {
                    Spacer()
                    Button("Done") { editingText = false }
                        .font(.system(size: 14, weight: .semibold, design: .rounded)).frame(minWidth: 64, minHeight: 44)
                        .accessibilityIdentifier("overlay.text.done")
                }.padding(.horizontal, 16).padding(.bottom, 4)
            }
        }
        .background(.ultraThinMaterial)
        .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .tint(VizWorkspaceStyle.accent)
        .scrollDismissesKeyboard(.interactively)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { editingText = false }.accessibilityIdentifier("overlay.keyboard.done") } }
        .task(id: tab) {
            guard tab == .text else { return }
#if DEBUG
            if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizVisualReviewTextTab"),
               ProcessInfo.processInfo.arguments.indices.contains(index + 1),
               ProcessInfo.processInfo.arguments[index + 1].lowercased() != "text" { return }
#endif
            try? await Task.sleep(for: .milliseconds(350))
            editingText = true
        }
#if DEBUG
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-VizVisualReviewKeyboard") else { return }
            try? await Task.sleep(for: .milliseconds(350)); editingText = true
        }
        .task {
            guard let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-VizVisualReviewTextTab"),
                  ProcessInfo.processInfo.arguments.indices.contains(index + 1),
                  let requested = Tab.allCases.first(where: { $0.rawValue.lowercased() == ProcessInfo.processInfo.arguments[index + 1].lowercased() }) else { return }
            tab = requested
        }
#endif
        .onChange(of: start) { _, value in length = min(length, max(0.1, timelineDuration - value)); updatePreview() }
        .onChange(of: length) { _, _ in updatePreview() }
        .onChange(of: draft) { _, _ in updatePreview() }
        .onDisappear { if !committed { cancel() } }
    }
    private var swatches: [String: Color] { ["white": .white, "black": .black, "red": .red, "yellow": .yellow, "blue": Color(red: 0, green: 0.4, blue: 1)] }
    @ViewBuilder private func fontChoice(_ title: String, key: String, design: Font.Design) -> some View {
        let selected = (draft.font ?? "system") == key
        Button { draft.font = key } label: {
            VStack(spacing: 8) {
                Text(draft.value.isEmpty ? "Aa" : draft.value).lineLimit(1).minimumScaleFactor(0.5)
                    .font(.system(size: 19, weight: weightValue, design: design))
                Text(title).font(.system(size: 10, weight: selected ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(selected ? .primary : .secondary)
            }.frame(maxWidth: .infinity).frame(height: 75)
                .background(selected ? VizWorkspaceStyle.accent.opacity(0.12) : VizWorkspaceStyle.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? VizWorkspaceStyle.accent : .clear, lineWidth: 1.5))
        }.buttonStyle(.plain).accessibilityLabel("\(title) font")
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
    private var weightValue: Font.Weight {
        switch draft.weight ?? "semibold" { case "regular": .regular; case "bold": .bold; default: .semibold }
    }
    private func updatePreview() {
        var value = draft
        value.start = ProjectTime(CMTime(seconds: start, preferredTimescale: 60000))
        value.duration = ProjectTime(CMTime(seconds: min(length, timelineDuration - start), preferredTimescale: 60000))
        preview(value)
    }
}

private struct AudioMixSheet: View {
    let duration: Double
    let apply: (AudioClipMix) -> Void
    @State private var draft: AudioClipMix
    @Environment(\.dismiss) private var dismiss
    init(duration: Double, mix: AudioClipMix?, apply: @escaping (AudioClipMix) -> Void) {
        self.duration = duration; self.apply = apply
        var initial = mix ?? AudioClipMix()
        let half = max(0, duration / 2)
        initial.fadeIn = min(initial.fadeIn, half)
        initial.fadeOut = min(initial.fadeOut, half)
        _draft = State(initialValue: initial)
    }
    var body: some View {
        NavigationStack {
            Form {
                Toggle("Mute", isOn: $draft.muted).accessibilityIdentifier("audio.mix.mute")
                VStack(alignment: .leading, spacing: 4) {
                    Text("Volume: \(Int(draft.volume * 100))%")
                    TimelinePlayheadSlider(position: Double(draft.volume), duration: 1,
                                           onSeek: { draft.volume = Float($0) }, onTrackingChanged: { _ in },
                                           identifier: "audio.mix.volume").frame(height: 44)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fade in: \(draft.fadeIn, specifier: "%.1f") s")
                    TimelinePlayheadSlider(position: draft.fadeIn, duration: max(0.01, duration / 2),
                                           onSeek: { draft.fadeIn = $0 }, onTrackingChanged: { _ in },
                                           identifier: "audio.mix.fadeIn").frame(height: 44)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fade out: \(draft.fadeOut, specifier: "%.1f") s")
                    TimelinePlayheadSlider(position: draft.fadeOut, duration: max(0.01, duration / 2),
                                           onSeek: { draft.fadeOut = $0 }, onTrackingChanged: { _ in },
                                           identifier: "audio.mix.fadeOut").frame(height: 44)
                }
            }
            .navigationTitle("Audio")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { apply(draft); dismiss() }.accessibilityIdentifier("audio.mix.apply") }
            }
        }
    }
}

private struct VoiceRecordingSheet: View {
    let maxDuration: Double
    let finished: (URL) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var recorder: AVAudioRecorder?
    @State private var timer: Timer?
    @State private var recording = false
    @State private var elapsed = 0.0
    @State private var permissionGranted = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 18) {
            Capsule().fill(.secondary.opacity(0.65)).frame(width: 36, height: 4).padding(.top, 12)
            HStack {
                Button { recorder?.stop(); dismiss() } label: {
                    Image("LUCCancel").resizable().scaledToFit().frame(width: 16, height: 16)
                        .frame(width: 44, height: 44).vizLiquidGlass(in: Circle())
                }.accessibilityLabel("Cancel voice recording")
                Spacer()
                Text("Voiceover").font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer()
                Button { stopAndUseRecording() } label: {
                    Image("LUCCheck").resizable().scaledToFit().frame(width: 17, height: 17)
                        .frame(width: 44, height: 44).vizLiquidGlass(in: Circle())
                }
                .disabled(recorder == nil || elapsed < 0.3)
                .accessibilityLabel("Add voice recording")
            }.padding(.horizontal, 12).frame(height: 44)
            Text(timeString(elapsed)).font(.system(size: 32, weight: .light, design: .rounded).monospacedDigit())
            Button { recording ? stopRecording() : startRecording() } label: {
                Image(systemName: recording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white).frame(width: 68, height: 68)
                    .background(recording ? Color.red : VizWorkspaceStyle.accent, in: Circle())
                    .vizLiquidGlass(in: Circle())
            }
            .disabled(!permissionGranted || (!recording && elapsed >= maxDuration))
            .accessibilityLabel(recording ? "Stop recording" : "Start voice recording")
            if let errorMessage {
                Text(errorMessage).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).padding(.horizontal, 24)
            } else {
                Text(permissionGranted ? "Record up to \(timeString(maxDuration))" : "Microphone access is needed")
                    .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .tint(VizWorkspaceStyle.accent)
        .task { requestPermission() }
        .onDisappear {
            timer?.invalidate(); timer = nil
            recorder?.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func requestPermission() {
        AVAudioApplication.requestRecordPermission { granted in
            DispatchQueue.main.async {
                permissionGranted = granted
                if !granted { errorMessage = "Allow microphone access in Settings to record a voiceover." }
            }
        }
    }
    private func startRecording() {
        do {
            if let priorURL = recorder?.url { try? FileManager.default.removeItem(at: priorURL) }
            elapsed = 0
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("viz-voice-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 44_100,
                                           AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96_000]
            let next = try AVAudioRecorder(url: url, settings: settings)
            next.prepareToRecord(); guard next.record() else { throw CocoaError(.fileWriteUnknown) }
            recorder = next; recording = true
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                DispatchQueue.main.async {
                    elapsed = min(maxDuration, recorder?.currentTime ?? elapsed)
                    if elapsed >= maxDuration { stopRecording() }
                }
            }
        } catch { errorMessage = error.localizedDescription }
    }
    private func stopRecording() {
        recorder?.stop(); recording = false
        timer?.invalidate(); timer = nil
    }
    private func stopAndUseRecording() {
        guard let url = recorder?.url, elapsed >= 0.3 else { return }
        stopRecording(); finished(url); dismiss()
    }
    private func timeString(_ seconds: Double) -> String {
        let value = max(0, Int(seconds))
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}

private struct TimelineStillPreviewOverlay: View {
    @ObservedObject var preview: TimelineStillPreview
    let player: AVPlayer
    let isPlaying: Bool
    var showsPlayControl = false
    var body: some View {
        ZStack(alignment: .top) {
            if !isPlaying, let image = preview.image {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fit)
                    .accessibilityLabel("Video preview")
                    .accessibilityValue(preview.submittedTime.map { String(format: "%.3f", $0) } ?? "")
                    .accessibilityIdentifier("timeline.preview.frame")
            }
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-Viz60PreviewTrace") {
                // The test reads this machine-readable counter as an integer;
                // localized Text interpolation can insert grouping separators.
                Text(verbatim: String(preview.inFlightSupersessions)).font(.system(size: 1)).opacity(0.01)
                    .accessibilityIdentifier("timeline.preview.supersessions")
            }
#endif
            if !isPlaying && preview.state == .pending {
                Text("Seeking…").font(.caption).padding(6)
                    .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityIdentifier("timeline.preview.pending")
            }
            if !isPlaying && preview.state == .failed {
                Text("Preview unavailable. Try seeking again.").font(.caption).padding(6)
                    .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityIdentifier("timeline.preview.failed")
            }
        }.allowsHitTesting(false)
            .overlay {
                if showsPlayControl, !isPlaying, preview.image != nil {
                    Button { player.play() } label: { VizIcon.play.image.resizable().scaledToFit().frame(width: 20, height: 20).padding(10).background(.black.opacity(0.75), in: Circle()) }
                        .disabled(preview.state == .pending)
                        .accessibilityLabel("Play")
                        .accessibilityIdentifier("timeline.preview.play")
                }
            }
    }
}

private struct CaptionGenerationSheet: View {
    let isGenerating: Bool
    let progress: Double
    let generate: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var target = "vi"
    private let languages = [("vi", "Vietnamese"), ("en", "English"), ("original", "Original language")]
    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(.secondary.opacity(0.65)).frame(width: 34, height: 4).padding(.top, 10)
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).frame(width: 44, height: 48) }
                    .accessibilityLabel("Close captions")
                Spacer()
                Text("Captions").font(.system(size: 18, weight: .semibold, design: .rounded))
                Spacer()
                Image(systemName: "waveform.badge.mic").font(.system(size: 17, weight: .medium)).frame(width: 44, height: 48).foregroundStyle(VizWorkspaceStyle.accent)
            }.padding(.horizontal, 12)
            VStack(spacing: 0) {
                captionRow(icon: "waveform", title: "Generate from", value: "Video audio · Auto-detect")
                Divider().overlay(.white.opacity(0.12)).padding(.leading, 48)
                HStack(spacing: 12) {
                    Image(systemName: "character.bubble").frame(width: 24).foregroundStyle(VizWorkspaceStyle.accent)
                    Text("Subtitle language").font(.system(size: 14, weight: .medium))
                    Spacer()
                    Picker("Subtitle language", selection: $target) {
                        ForEach(languages, id: \.0) { Text($0.1).tag($0.0) }
                    }.labelsHidden().tint(.secondary).accessibilityIdentifier("timeline.captions.language")
                }.frame(height: 58).padding(.horizontal, 16)
                Divider().overlay(.white.opacity(0.12)).padding(.leading, 48)
                captionRow(icon: "textformat", title: "Style", value: "Clean · readable")
                Divider().overlay(.white.opacity(0.12)).padding(.leading, 48)
                captionRow(icon: "slider.horizontal.3", title: "Transcription", value: "On-device · synced")
            }
            .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 16).padding(.top, 14)
            Spacer(minLength: 10)
            if isGenerating {
                ProgressView(value: progress).tint(VizWorkspaceStyle.accent).padding(.horizontal, 18).padding(.bottom, 8)
            }
            Button {
                generate(target == "original" ? nil : target)
            } label: {
                HStack(spacing: 8) {
                    if isGenerating { ProgressView().tint(.black) }
                    else { Image(systemName: "waveform.badge.mic") }
                    Text(isGenerating ? "Generating captions…" : "Generate Captions")
                }
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 54)
                .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .disabled(isGenerating).padding(.horizontal, 18).padding(.bottom, 16)
            .accessibilityIdentifier("timeline.captions.generate")
        }
    }
    private func captionRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).frame(width: 24).foregroundStyle(VizWorkspaceStyle.accent)
            Text(title).font(.system(size: 14, weight: .medium))
            Spacer(minLength: 4)
            Text(value).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
        }.frame(height: 58).padding(.horizontal, 16)
    }
}

/// Uses the real iOS emoji/sticker keyboard. Pasted sticker attachments become
/// transparent image layers; regular emoji remain crisp system text layers.
private struct SystemStickerPickerSheet: View {
    let onSticker: (UIImage) -> Void
    let onEmoji: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    var body: some View {
        VStack(spacing: 16) {
            Capsule().fill(.secondary.opacity(0.65)).frame(width: 34, height: 4).padding(.top, 10)
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).frame(width: 42, height: 42) }
                Spacer()
                Text("Stickers").font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()
                Button("Done") {
                    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !value.isEmpty { onEmoji(value) } else { dismiss() }
                }.font(.system(size: 13, weight: .semibold)).frame(width: 52, height: 42)
            }.padding(.horizontal, 14)
            Text("Open the emoji keyboard, switch to Stickers, then tap a sticker to add it to your video.")
                .font(.system(size: 12, weight: .regular, design: .rounded)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).padding(.horizontal, 28)
            StickerKeyboardTextView(text: $text, onSticker: onSticker)
                .frame(height: 70).padding(.horizontal, 18)
            Spacer(minLength: 0)
        }
        .background(Color(uiColor: .systemBackground))
        .task { try? await Task.sleep(for: .milliseconds(350)); NotificationCenter.default.post(name: .vizStickerFocus, object: nil) }
    }
}

private extension Notification.Name { static let vizStickerFocus = Notification.Name("vizStickerFocus") }

private struct StickerKeyboardTextView: UIViewRepresentable {
    @Binding var text: String
    let onSticker: (UIImage) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.7)
        view.layer.cornerRadius = 14
        view.font = .systemFont(ofSize: 22)
        view.textColor = .label
        view.text = text
        view.keyboardType = .default
        view.returnKeyType = .done
        view.delegate = context.coordinator
        context.coordinator.view = view
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.focus), name: .vizStickerFocus, object: nil)
        DispatchQueue.main.async { view.becomeFirstResponder() }
        return view
    }
    func updateUIView(_ view: UITextView, context: Context) { if view.text != text { view.text = text } }
    static func dismantleUIView(_ view: UITextView, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(coordinator)
        view.resignFirstResponder()
    }
    final class Coordinator: NSObject, UITextViewDelegate {
        let parent: StickerKeyboardTextView
        weak var view: UITextView?
        init(_ parent: StickerKeyboardTextView) { self.parent = parent }
        @objc func focus() { view?.becomeFirstResponder() }
        func textViewDidChange(_ textView: UITextView) {
            let full = textView.attributedText ?? NSAttributedString(string: textView.text)
            var picked: UIImage?
            full.enumerateAttribute(.attachment, in: NSRange(location: 0, length: full.length)) { value, _, stop in
                guard let attachment = value as? NSTextAttachment else { return }
                picked = attachment.image ?? attachment.fileWrapper?.regularFileContents.flatMap(UIImage.init(data:))
                if picked != nil { stop.pointee = true }
            }
            if let picked { parent.onSticker(picked); return }
            parent.text = textView.text
        }
    }
}


private struct TransitionSheet: View {
    let duration: Double
    let apply: (Double) -> Void
    @State private var draft: Double
    @Environment(\.dismiss) private var dismiss
    init(duration: Double, apply: @escaping (Double) -> Void) {
        self.duration = duration
        self.apply = apply
        _draft = State(initialValue: duration)
    }
    var body: some View {
        VStack(spacing: 10) {
            Capsule().fill(.secondary.opacity(0.65)).frame(width: 34, height: 4).padding(.top, 9)
            HStack {
                Button { dismiss() } label: { Image("LUCCancel").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 44, height: 44) }
                    .accessibilityLabel("Cancel transition")
                Spacer()
                Text("Clip fade").font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer()
                Button { apply(draft); dismiss() } label: { Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 44, height: 44) }
                    .accessibilityLabel("Apply transition").accessibilityIdentifier("clip.transition.apply")
            }.padding(.horizontal, 12).frame(height: 44)
            Text("Fade through black at the clip edges").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                transitionOption("None", value: 0)
                transitionOption("0.35 s", value: 0.35)
                transitionOption("0.7 s", value: 0.7)
            }.padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .background(.ultraThinMaterial).tint(VizWorkspaceStyle.accent)
    }
    private func transitionOption(_ title: String, value: Double) -> some View {
        Button { draft = value } label: {
            Text(title).font(.system(size: 13, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(draft == value ? Color.primary : Color.primary.opacity(0.08), in: Capsule())
                .foregroundStyle(draft == value ? Color(uiColor: .systemBackground) : Color.primary)
        }.accessibilityAddTraits(draft == value ? .isSelected : [])
    }
}

/// Separate 44-point controls remain usable when a clip is narrower than two handles.
private struct ClipSpeedSheet: View {
    let sourceDuration: Double
    let apply: (Double) -> Void
    @State private var logarithm: Double
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, apply: @escaping (Double) -> Void) {
        self.apply = apply; self.sourceDuration = clip.duration.time.seconds
        _logarithm = State(initialValue: log10(clip.playbackRate))
    }
    var body: some View {
        VStack(spacing: 8) {
            Capsule().fill(.secondary.opacity(0.65)).frame(width: 34, height: 4).padding(.top, 9)
            HStack {
                Button { dismiss() } label: { Image("LUCBack").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 44, height: 44) }
                    .accessibilityLabel("Cancel speed")
                Spacer()
                Text("Speed").font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer()
                Button { apply(min(10, max(0.1, pow(10, logarithm)))); dismiss() } label: {
                    Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 44, height: 44)
                }.accessibilityLabel("Apply speed").accessibilityIdentifier("clip.speed.apply")
            }.padding(.horizontal, 12).frame(height: 44)
            HStack(spacing: 8) {
                VizIcon.speed.image.resizable().scaledToFit().frame(width: 18, height: 18).foregroundStyle(VizWorkspaceStyle.accent)
                Text("\(pow(10, logarithm), specifier: "%.2f")×")
                    .font(.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit())
                Spacer()
                Text("\(sourceDuration / pow(10, logarithm), specifier: "%.1f")s")
                    .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit()).foregroundStyle(.secondary)
            }.padding(.horizontal, 20)
            Slider(value: $logarithm, in: -1...1)
                .accessibilityValue(String(format: "%.2f×", pow(10, logarithm)))
                .accessibilityIdentifier("clip.speed.value")
                .padding(.horizontal, 16)
            HStack(spacing: 0) {
                ForEach([0.5, 1.0, 2.0, 4.0], id: \.self) { rate in
                    Button("\(rate, specifier: "%.1f")×") { logarithm = log10(rate) }
                        .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(abs(pow(10, logarithm) - rate) < 0.03 ? VizWorkspaceStyle.accent : Color.secondary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .accessibilityLabel("Set speed to \(rate) times")
                }
                Button { logarithm = 0 } label: { Image(systemName: "arrow.counterclockwise").frame(width: 40, height: 38) }
                    .accessibilityLabel("Reset speed").accessibilityIdentifier("clip.speed.reset")
            }.padding(.horizontal, 12)
        }
        .background(.ultraThinMaterial).tint(VizWorkspaceStyle.accent)
    }
}

private struct ClipFramingSheet: View {
    let clip: ProjectClip
    let player: AVPlayer
    @ObservedObject var previewState: TimelineStillPreview
    let isPlaying: Bool
    let canvas: CGSize?
    let preview: (ClipFraming) -> Void
    let cancel: () -> Void
    let apply: (ClipFraming) -> Void
    @State private var draft: ClipFraming
    @State private var applied = false
    @State private var dragOrigin: CGPoint?
    @State private var zoomOrigin: Double?
    @State private var cropEditing = false
    @State private var cropDraft = CanvasCrop()
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, player: AVPlayer, previewState: TimelineStillPreview, isPlaying: Bool,
         canvas: CGSize?, preview: @escaping (ClipFraming) -> Void, cancel: @escaping () -> Void,
         apply: @escaping (ClipFraming) -> Void) {
        self.clip = clip; self.player = player; self.previewState = previewState; self.isPlaying = isPlaying
        self.canvas = canvas; self.preview = preview; self.cancel = cancel; self.apply = apply
        _draft = State(initialValue: clip.framing ?? ClipFraming())
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    GeometryReader { geometry in
                        ZStack {
                            Color.black
                            VideoPlayer(player: player).allowsHitTesting(false)
                            TimelineStillPreviewOverlay(preview: previewState, player: player, isPlaying: isPlaying, showsPlayControl: false)
                                .allowsHitTesting(false)
                            Rectangle().stroke(.white.opacity(0.35), lineWidth: 1).padding(1).allowsHitTesting(false)
                        }
                        .overlay {
                            if cropEditing {
                                CanvasCropOverlay(crop: $cropDraft)
                            } else {
                            FramingGestureControl(
                                pan: { translation in
                                    if dragOrigin == nil { dragOrigin = CGPoint(x: draft.x, y: draft.y) }
                                    guard let origin = dragOrigin, geometry.size.width > 0, geometry.size.height > 0 else { return }
                                    draft.x = min(1, max(-1, origin.x + translation.width / geometry.size.width))
                                    draft.y = min(1, max(-1, origin.y + translation.height / geometry.size.height))
                                }, panEnd: { dragOrigin = nil }, panCancel: {
                                    if let origin = dragOrigin { draft.x = origin.x; draft.y = origin.y }; dragOrigin = nil
                                },
                                pinch: { scale in
                                    if zoomOrigin == nil { zoomOrigin = draft.zoom }
                                    draft.zoom = min(3, max(1, (zoomOrigin ?? 1) * scale))
                                }, pinchEnd: { zoomOrigin = nil }, pinchCancel: {
                                    if let origin = zoomOrigin { draft.zoom = origin }; zoomOrigin = nil
                                })
                            }
                        }
                    }
                    .aspectRatio(canvas.map { $0.width / max(1, $0.height) } ?? 1, contentMode: .fit)
                    .frame(maxHeight: 240)
                if !cropEditing {
                Picker("Canvas fit", selection: $draft.fill) {
                    Text("Fit").tag(false); Text("Fill").tag(true)
                }.pickerStyle(.segmented).accessibilityIdentifier("clip.frame.mode")
                control("Zoom", value: $draft.zoom, range: 1...3, id: "clip.frame.zoom")
                control("Horizontal position", value: $draft.x, range: -1...1, id: "clip.frame.x")
                control("Vertical position", value: $draft.y, range: -1...1, id: "clip.frame.y")
                Button {
                    cropDraft = draft.crop ?? CanvasCrop()
                    var uncropped = draft; uncropped.crop = nil
                    preview(uncropped)
                    cropEditing = true
                } label: { Label("Crop", systemImage: "crop.rotate").frame(maxWidth: .infinity, minHeight: 44) }.disabled(cropEditing)
                    .accessibilityIdentifier("clip.frame.crop")
                Button {
                    let turns = ((draft.rotationQuarterTurns ?? 0) + 1) % 4
                    draft.rotationQuarterTurns = turns == 0 ? nil : turns
                } label: { Label("Rotate", systemImage: "rotate.right").frame(maxWidth: .infinity, minHeight: 44) }
                    .accessibilityValue("\((draft.rotationQuarterTurns ?? 0) * 90) degrees")
                    .accessibilityIdentifier("clip.frame.rotate")
                Button { draft = ClipFraming() } label: { Image(systemName: "arrow.counterclockwise").frame(maxWidth: .infinity, minHeight: 44) }
                    .accessibilityLabel("Reset framing").accessibilityIdentifier("clip.frame.reset")
                } else {
                    control("Crop left", value: Binding(get: { cropDraft.x }, set: { cropDraft.x = min($0, max(0, 1 - cropDraft.width)) }), range: 0...max(0.001, 1 - cropDraft.width), id: "clip.crop.x")
                    control("Crop top", value: Binding(get: { cropDraft.y }, set: { cropDraft.y = min($0, max(0, 1 - cropDraft.height)) }), range: 0...max(0.001, 1 - cropDraft.height), id: "clip.crop.y")
                    control("Crop width", value: Binding(get: { cropDraft.width }, set: { cropDraft.width = min($0, 1 - cropDraft.x) }), range: 0.1...max(0.100001, 1 - cropDraft.x), id: "clip.crop.width")
                    control("Crop height", value: Binding(get: { cropDraft.height }, set: { cropDraft.height = min($0, 1 - cropDraft.y) }), range: 0.1...max(0.100001, 1 - cropDraft.y), id: "clip.crop.height")
                }
                }.padding()
            }
            .background(.ultraThinMaterial)
            .navigationTitle("Frame")
            .navigationBarTitleDisplayMode(.inline)
            .tint(VizWorkspaceStyle.accent)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if cropEditing { cropEditing = false; preview(draft) } else { dismiss() }
                    } label: {
                        Image("LUCBack").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 40, height: 40)
                    }
                    .accessibilityLabel(cropEditing ? "Cancel crop" : "Cancel frame")
                }
                ToolbarItem(placement: .confirmationAction) {
                    if cropEditing {
                        Button {
                            draft.crop = cropDraft == CanvasCrop() ? nil : cropDraft
                            cropEditing = false
                            preview(draft)
                        } label: { Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 40, height: 40) }
                            .accessibilityLabel("Finish crop").accessibilityIdentifier("clip.frame.crop.done")
                    } else {
                        Button { applied = true; apply(draft); dismiss() } label: {
                            Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 40, height: 40)
                        }.accessibilityLabel("Apply frame").accessibilityIdentifier("clip.frame.apply")
                    }
                }
            }
        }
        .onChange(of: draft) { _, value in preview(value) }
        .onDisappear { if !applied { cancel() } }
    }
    private func control(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, id: String) -> some View {
        VStack(alignment: .leading) {
            HStack {
                Image(systemName: framingControlIcon(title)).font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.2f", value.wrappedValue)).font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }.accessibilityHidden(true)
            Slider(value: value, in: range).accessibilityIdentifier(id)
                .accessibilityLabel(title)
        }
    }
    private func framingControlIcon(_ title: String) -> String {
        if title.localizedCaseInsensitiveContains("width") || title.localizedCaseInsensitiveContains("horizontal") { return "arrow.left.and.right" }
        if title.localizedCaseInsensitiveContains("height") || title.localizedCaseInsensitiveContains("vertical") { return "arrow.up.and.down" }
        if title.localizedCaseInsensitiveContains("zoom") { return "plus.magnifyingglass" }
        return "crop"
    }
}

/// Rectangle coordinates are normalized to the project canvas, not the source file.
private struct CanvasCropOverlay: View {
    @Binding var crop: CanvasCrop
    @State private var start: CanvasCrop?
    @GestureState private var dragActive = false
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let x = crop.x * size.width, y = crop.y * size.height
            let width = crop.width * size.width, height = crop.height * size.height
            ZStack(alignment: .topLeading) {
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .frame(width: width, height: height)
                    .overlay { Rectangle().stroke(VizWorkspaceStyle.accent, lineWidth: 2) }
                    .position(x: x + width / 2, y: y + height / 2)
                    .gesture(drag(size: size, edge: 0))
                    .accessibilityLabel("Move crop rectangle")
                    .accessibilityValue(String(format: "%.3f,%.3f,%.3f,%.3f", crop.x, crop.y, crop.width, crop.height))
                    .accessibilityIdentifier("clip.crop.move")
                handle(size: size, x: x, y: y, edge: 1, label: "Crop top left")
                handle(size: size, x: x + width, y: y + height, edge: 2, label: "Crop bottom right")
            }
        }.onChange(of: dragActive) { _, active in
            if !active, let initial = start { crop = initial; start = nil }
        }
    }
    private func handle(size: CGSize, x: CGFloat, y: CGFloat, edge: Int, label: String) -> some View {
        let centerX = min(max(22, x), max(22, size.width - 22))
        let centerY = min(max(22, y), max(22, size.height - 22))
        return Circle().fill(VizWorkspaceStyle.accent).frame(width: 12, height: 12)
            .offset(x: x - centerX, y: y - centerY)
            .frame(width: 44, height: 44).contentShape(Rectangle())
            .position(x: centerX, y: centerY)
            .highPriorityGesture(drag(size: size, edge: edge))
            .accessibilityLabel(label)
            .accessibilityIdentifier(edge == 1 ? "clip.crop.topLeft" : "clip.crop.bottomRight")
    }
    private func drag(size: CGSize, edge: Int) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .updating($dragActive) { _, active, _ in active = true }
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                if start == nil { start = crop }
                guard let initial = start else { return }
                let dx = Double(value.translation.width / size.width), dy = Double(value.translation.height / size.height)
                if edge == 0 {
                    crop.x = min(max(0, initial.x + dx), 1 - initial.width)
                    crop.y = min(max(0, initial.y + dy), 1 - initial.height)
                } else if edge == 1 {
                    let right = initial.x + initial.width, bottom = initial.y + initial.height
                    crop.x = min(max(0, initial.x + dx), right - 0.1)
                    crop.y = min(max(0, initial.y + dy), bottom - 0.1)
                    crop.width = right - crop.x; crop.height = bottom - crop.y
                } else {
                    crop.width = min(max(0.1, initial.width + dx), 1 - initial.x)
                    crop.height = min(max(0.1, initial.height + dy), 1 - initial.y)
                }
            }
            .onEnded { _ in start = nil }
    }
}

/// The visible preview has a native hit target; sliders remain the accessible
/// alternative for precise position and zoom adjustments.
private struct FramingGestureControl: UIViewRepresentable {
    let pan: (CGSize) -> Void
    let panEnd: () -> Void
    let panCancel: () -> Void
    let pinch: (CGFloat) -> Void
    let pinchEnd: () -> Void
    let pinchCancel: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .custom)
        button.backgroundColor = .clear
        button.accessibilityLabel = "Framing preview. Drag to position or pinch to zoom."
        button.accessibilityIdentifier = "clip.frame.preview"
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:)))
        pan.delegate = context.coordinator; pinch.delegate = context.coordinator
        button.addGestureRecognizer(pan); button.addGestureRecognizer(pinch)
        return button
    }
    func updateUIView(_ view: UIButton, context: Context) { context.coordinator.parent = self }
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: FramingGestureControl
        init(_ parent: FramingGestureControl) { self.parent = parent }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
        @objc func pan(_ recognizer: UIPanGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed:
                let value = recognizer.translation(in: recognizer.view)
                parent.pan(CGSize(width: value.x, height: value.y))
            case .ended: parent.panEnd()
            case .cancelled, .failed: parent.panCancel()
            default: break
            }
        }
        @objc func pinch(_ recognizer: UIPinchGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed: parent.pinch(recognizer.scale)
            case .ended: parent.pinchEnd()
            case .cancelled, .failed: parent.pinchCancel()
            default: break
            }
        }
    }
}

private struct ClipAdjustmentsSheet: View {
    let clip: ProjectClip
    let sourceURL: URL
    let player: AVPlayer
    @ObservedObject var previewState: TimelineStillPreview
    let isPlaying: Bool
    let canvas: CGSize?
    let preview: (ClipAdjustments) -> Void
    let cancel: () -> Void
    let apply: (ClipAdjustments, Bool) -> Void
    @State private var draft: ClipAdjustments
    @State private var applied = false
    @State private var comparing = false
    @State private var resetting = false
    @State private var applyToAll = false
    @Environment(\.dismiss) private var dismiss
    init(clip: ProjectClip, sourceURL: URL, player: AVPlayer, previewState: TimelineStillPreview, isPlaying: Bool, canvas: CGSize?, preview: @escaping (ClipAdjustments) -> Void, cancel: @escaping () -> Void, apply: @escaping (ClipAdjustments, Bool) -> Void) {
        self.clip = clip; self.sourceURL = sourceURL; self.player = player; self.previewState = previewState; self.isPlaying = isPlaying; self.canvas = canvas
        self.preview = preview; self.cancel = cancel; self.apply = apply
        _draft = State(initialValue: clip.adjustments ?? ClipAdjustments())
    }
    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(.secondary.opacity(0.62)).frame(width: 36, height: 4)
                .padding(.top, 10).padding(.bottom, 4).accessibilityHidden(true)
            HStack(spacing: 8) {
                Button { dismiss() } label: { Image("LUCCancel").resizable().scaledToFit().frame(width: 16, height: 16).frame(width: 44, height: 44) }
                    .accessibilityLabel("Cancel adjustments").accessibilityIdentifier("clip.effect.cancel")
                Spacer(minLength: 0)
                Text("Adjust").font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
                Button { applied = true; apply(draft, applyToAll); dismiss() } label: {
                    Image("LUCCheck").resizable().scaledToFit().frame(width: 18, height: 18).frame(width: 44, height: 44)
                }.accessibilityLabel("Apply adjustments").accessibilityIdentifier("clip.effect.apply")
            }
            .padding(.horizontal, 12).frame(height: 44)
            VStack(spacing: 0) {
                adjustment("Brightness", value: $draft.brightness, range: -0.5...0.5, id: "clip.effect.brightness")
                adjustment("Contrast", value: $draft.contrast, range: 0.5...1.5, id: "clip.effect.contrast")
                adjustment("Saturation", value: $draft.saturation, range: 0...2, id: "clip.effect.saturation")
            }
            HStack(spacing: 12) {
                Button("Reset") {
                    resetting = true
                    draft = ClipAdjustments()
                    preview(ClipAdjustments())
                    DispatchQueue.main.async { resetting = false }
                }.font(.system(size: 12, weight: .medium, design: .rounded))
                    .accessibilityIdentifier("clip.effect.reset")
                Button { applyToAll.toggle() } label: {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 42, height: 40).vizLiquidGlass(in: Capsule())
                        .foregroundStyle(applyToAll ? VizWorkspaceStyle.accent : .secondary)
                }
                .accessibilityLabel(applyToAll ? "Apply to all clips" : "Apply to this clip")
                .accessibilityHint("Toggle to apply the adjustment to every clip in the project.")
                Spacer(minLength: 0)
                Button {} label: {
                    Image(systemName: comparing ? "eye.fill" : "eye")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 42, height: 40).vizLiquidGlass(in: Capsule())
                }
                .buttonStyle(.plain)
                .simultaneousGesture(LongPressGesture(minimumDuration: 0, maximumDistance: 80)
                    .onChanged { _ in
                        guard !comparing else { return }
                        comparing = true
                        preview(clip.adjustments ?? ClipAdjustments())
                    }
                    .onEnded { _ in
                        comparing = false
                        preview(draft)
                    })
                .accessibilityLabel("Press and hold to compare with original")
                .accessibilityIdentifier("clip.effect.compare")
            }.padding(.horizontal, 20).frame(height: 48)
            Spacer(minLength: 0)
        }
        .background(.ultraThinMaterial)
        .vizLiquidGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .tint(VizWorkspaceStyle.accent)
        .onChange(of: draft) { _, value in
            guard !comparing, !resetting else { return }
            if !value.enabled {
                var active = value; active.enabled = true
                draft = active; preview(active)
            } else { preview(value) }
        }
        .onDisappear { if !applied { cancel() } }
    }
    private func adjustment(_ title: String, value: Binding<Float>, range: ClosedRange<Float>, id: String) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.system(size: 12, weight: .medium, design: .rounded))
                Spacer(minLength: 12)
                Text(value.wrappedValue, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }.frame(height: 20)
            Slider(value: value, in: range).accessibilityIdentifier(id)
                .frame(height: 30)
        }.padding(.horizontal, 20).frame(height: 54)
    }
}
