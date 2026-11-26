import SwiftUI
import AVFoundation
import PhotosUI
import UniformTypeIdentifiers

/// A media-first project browser. Project identity always travels with the
/// selected catalog entry into the editor.
struct ProjectsHome: View {
    let editorRouteChanged: (Bool) -> Void
    private let catalog = VizProjectCatalog()
    @State private var entries: [VizProjectCatalog.Entry] = []
    @State private var creatingProject = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var pendingImport: [PhotosPickerItem] = []
    @State private var pendingFileURLs: [URL] = []
    @State private var pickingFiles = false
    @State private var pickingPhotos = false
    @State private var visualReviewPicker = false
    @State private var deleting: VizProjectCatalog.Entry?
    @State private var showingDelete = false
    @State private var opening: VizProjectCatalog.Entry?
    @State private var selectingProjects = false
    @State private var selectedProjects: Set<UUID> = []
    @AppStorage("viz.lastProjectID") private var lastProjectID = ""
    @State private var error: String?
    #if DEBUG
    @State private var didRunVisualReviewRoute = false
    #endif

    init(editorRouteChanged: @escaping (Bool) -> Void = { _ in }) {
        self.editorRouteChanged = editorRouteChanged
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if entries.isEmpty {
                    emptyState
                } else {
                    projectSection
                }
            }
            .padding(.horizontal, VizDesignMetrics.pageInset)
            .padding(.top, 10)
            .padding(.bottom, 20)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(VizDesignMetrics.pageBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            refresh()
#if DEBUG
            // Visual review only: open an existing project by ID without adding
            // a release-build route or touching project contents.
            let arguments = ProcessInfo.processInfo.arguments
            guard !didRunVisualReviewRoute else { return }
            didRunVisualReviewRoute = true
            if arguments.contains("-VizVisualReviewFixtureProject") {
                Task { @MainActor in
                    await Task.yield()
                    guard opening == nil, let entry = try? catalog.createUntitled() else { return }
                    refresh()
                    opening = entry
                }
            }
            if let index = arguments.firstIndex(of: "-VizVisualReviewProject"),
               arguments.indices.contains(index + 1),
               let id = UUID(uuidString: arguments[index + 1]) {
                Task { @MainActor in
                    await Task.yield()
                    guard let entry = entries.first(where: { $0.id == id }) else { return }
                    opening = entry
                }
            }
            if arguments.contains("-VizVisualReviewPicker") {
                Task { @MainActor in
                    await Task.yield()
                    visualReviewPicker = true
                }
            }
#endif
        }
        .navigationDestination(item: $opening) { entry in
            TimelineEditorView(directory: catalog.directory(for: entry.id), projectID: entry.id, initialSelection: pendingImport, initialFileURLs: pendingFileURLs)
                .onAppear { editorRouteChanged(true) }
                .onDisappear { editorRouteChanged(false); creatingProject = false; pendingImport = []; pendingFileURLs = []; refresh() }
        }
        .confirmationDialog("Delete this project?", isPresented: $showingDelete, titleVisibility: .visible) {
            Button("Delete Project", role: .destructive) {
                if let entry = deleting { perform { try catalog.delete(entry.id) } }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("Only this project’s app-owned media and edits will be removed.")
        }
        .alert("Unable to continue", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
        .onChange(of: photoSelection) { _, items in
            guard !items.isEmpty else { return }
            createProject(importing: items)
        }
        .fileImporter(isPresented: $pickingFiles, allowedContentTypes: [.movie, .video, .audiovisualContent, .image], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): createProject(importingFiles: urls)
            case .failure(let error): self.error = error.localizedDescription
            }
        }
        .photosPicker(isPresented: $pickingPhotos, selection: $photoSelection,
                      maxSelectionCount: 10, selectionBehavior: .ordered,
                      matching: .any(of: [.videos, .images]))
#if DEBUG
        .photosPicker(isPresented: $visualReviewPicker, selection: $photoSelection,
                      maxSelectionCount: 10, selectionBehavior: .ordered,
                      matching: .any(of: [.videos, .images]))
#endif
        .accessibilityIdentifier("projects.home")
    }

    private var header: some View {
        HStack(spacing: 12) {
            Spacer(minLength: 4)
            PhotosPicker(selection: $photoSelection, maxSelectionCount: 10, selectionBehavior: .ordered,
                         matching: .any(of: [.videos, .images])) {
                Image(systemName: "plus").font(.system(size: 27, weight: .regular))
                    .foregroundStyle(.white).frame(width: 58, height: 58)
                    .background(VizDesignMetrics.accent, in: Circle())
                    .vizLiquidGlass(in: Circle())
            }
            .contextMenu {
                Button("Photos", systemImage: "photo.on.rectangle") { pickingPhotos = true }
                Button("Files", systemImage: "folder") { pickingFiles = true }
            }
            .disabled(creatingProject)
            .accessibilityIdentifier("projects.import")
            .accessibilityLabel("Import videos or photos")
        }
        .frame(height: 58)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            VizIcon.projects.image.resizable().scaledToFit().frame(width: 30, height: 30)
                .foregroundStyle(VizDesignMetrics.secondaryText.opacity(0.72))
            Text("No projects yet")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text("Import photos or videos to start an edit.")
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundStyle(VizDesignMetrics.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 430)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("projects.emptyState")
    }

    private var projectSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if selectingProjects {
                HStack { Text("\(selectedProjects.count) selected"); Spacer(); Button("Select all") { selectedProjects = Set(entries.map(\.id)) }; Button("Done") { selectingProjects = false; selectedProjects = [] } }
                    .font(.system(size: 13, weight: .medium, design: .rounded))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 3), spacing: 7) {
                ForEach(entries) { entry in projectCard(entry) }
            }
        }
    }

    private func projectCard(_ entry: VizProjectCatalog.Entry) -> some View {
        Button {
            if selectingProjects { if selectedProjects.contains(entry.id) { selectedProjects.remove(entry.id) } else { selectedProjects.insert(entry.id) } }
            else { open(entry) }
        } label: {
            ProjectPoster(directory: catalog.directory(for: entry.id), kind: .wide)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(selectedProjects.contains(entry.id) ? VizDesignMetrics.accent : .clear, lineWidth: 2))
        }
        .buttonStyle(VizPressStyle())
        .contextMenu {
            Button("Open", systemImage: "arrow.up.right") { open(entry) }
            Button("Duplicate", systemImage: "plus.square.on.square") { perform { _ = try catalog.duplicate(entry.id) } }
            Button("Select", systemImage: "checkmark.circle") { selectingProjects = true; selectedProjects.insert(entry.id) }
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = entry; showingDelete = true }
        }
        .accessibilityIdentifier("projects.open.\(entry.id.uuidString)")
    }

    private func projectActions(_ entry: VizProjectCatalog.Entry) -> some View {
        Menu {
            Button("Open", systemImage: "arrow.up.right") { open(entry) }
            Button("Duplicate", systemImage: "plus.square.on.square") { perform { _ = try catalog.duplicate(entry.id) } }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = entry; showingDelete = true }
        } label: {
            VizIcon.more.image.resizable().scaledToFit().frame(width: 17, height: 17)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.black.opacity(0.58), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.8))
                .contentShape(Circle())
        }
        .accessibilityLabel("Project options, created \((entry.createdAt ?? entry.modified).formatted(date: .abbreviated, time: .omitted))")
        .accessibilityIdentifier("projects.options.\(entry.id.uuidString)")
    }

    private func hasMedia(_ entry: VizProjectCatalog.Entry) -> Bool {
        (try? TimelineProjectStore(directory: catalog.directory(for: entry.id)).load().clips.isEmpty) == false
    }
    private func projectSummary(for entry: VizProjectCatalog.Entry) -> String {
        guard let project = try? TimelineProjectStore(directory: catalog.directory(for: entry.id)).load() else { return "0 clips" }
        let clips = project.clips.count
        let seconds = project.clips.reduce(0) { $0 + $1.timelineDuration.seconds }
        return "\(clips) clips · \(seconds >= 60 ? String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60) : String(format: "%.0fs", seconds))"
    }
    private func projectDate(_ entry: VizProjectCatalog.Entry) -> String {
        (entry.createdAt ?? entry.modified).formatted(.dateTime.day().month(.abbreviated).year())
    }
    private func refresh() { do { entries = try catalog.list() } catch { self.error = error.localizedDescription } }
    private func createProject(importing items: [PhotosPickerItem]) {
        guard !creatingProject else { return }
        creatingProject = true
        do {
            pendingImport = items
            let entry = try catalog.createUntitled()
            refresh()
            lastProjectID = entry.id.uuidString
            withAnimation(VizDesignMetrics.navigationMotion) { opening = entry }
        } catch {
            pendingImport = []
            photoSelection = []
            creatingProject = false
            self.error = error.localizedDescription
        }
    }
    private func createProject(importingFiles urls: [URL]) {
        guard !creatingProject, !urls.isEmpty else { return }
        creatingProject = true
        do {
            pendingFileURLs = urls
            let entry = try catalog.createUntitled()
            refresh()
            lastProjectID = entry.id.uuidString
            withAnimation(VizDesignMetrics.navigationMotion) { opening = entry }
        } catch {
            pendingFileURLs = []
            creatingProject = false
            self.error = error.localizedDescription
        }
    }
    private func open(_ entry: VizProjectCatalog.Entry) {
        guard !creatingProject else { return }
        creatingProject = true
        lastProjectID = entry.id.uuidString
        withAnimation(VizDesignMetrics.navigationMotion) { opening = entry }
    }
    private func perform(_ action: () throws -> Void) {
        do { try action(); refresh() } catch { self.error = error.localizedDescription }
    }
}
private struct ProjectPoster: View {
    enum Kind { case portrait, wide }
    let directory: URL
    let kind: Kind
    @State private var image: UIImage?
    @State private var durationLabel = ""

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                VizDesignMetrics.mediaWell
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height).clipped()
                } else {
                    posterEmpty
                }
                if !durationLabel.isEmpty, kind == .portrait {
                    Text(durationLabel).font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 5)
                        .background(.black.opacity(0.64), in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(10)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .task(id: directory) { await loadPoster() }
        .accessibilityHidden(true)
    }

    private var posterEmpty: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.10, green: 0.12, blue: 0.14), Color(red: 0.055, green: 0.065, blue: 0.075)], startPoint: .topLeading, endPoint: .bottomTrailing)
            VizIcon.film.image.resizable().scaledToFit().frame(width: 20, height: 20)
                .foregroundStyle(.white.opacity(0.32))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @MainActor private func loadPoster() async {
        image = nil; durationLabel = ""
        guard let project = try? TimelineProjectStore(directory: directory).load(), let clip = project.clips.first else { return }
        let seconds = project.clips.reduce(0) { $0 + $1.timelineDuration.seconds }
        if seconds.isFinite, seconds > 0 {
            durationLabel = seconds >= 60 ? String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60) : String(format: "%.0fs", seconds)
        }
        guard clip.filename == URL(fileURLWithPath: clip.filename).lastPathComponent else { return }
        let asset = AVURLAsset(url: directory.appendingPathComponent(clip.filename))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 800)
        guard let frame = try? await generator.image(at: clip.start.time), !Task.isCancelled else { return }
        image = UIImage(cgImage: frame.image)
    }
}
