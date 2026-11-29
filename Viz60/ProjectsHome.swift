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
    @State private var showingBulkDelete = false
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
            .padding(.top, 18)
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
            if let index = arguments.firstIndex(of: "-Viz60ReviewMedia"),
               arguments.indices.contains(index + 1),
               ProcessInfo.processInfo.environment[Viz60Storage.testKey] != nil {
                let filename = arguments[index + 1]
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                guard filename == URL(fileURLWithPath: filename).lastPathComponent,
                      FileManager.default.fileExists(atPath: docs.appendingPathComponent(filename).path) else {
                    error = "Review media is missing. Copy the selected video into the test app first."
                    return
                }
                Task { @MainActor in
                    await Task.yield()
                    createProject(importingFiles: [docs.appendingPathComponent(filename)])
                }
            }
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
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError { self.error = error.localizedDescription }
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
        .confirmationDialog("Delete selected projects?", isPresented: $showingBulkDelete, titleVisibility: .visible) {
            Button("Delete \(selectedProjects.count) projects", role: .destructive) {
                perform {
                    for id in selectedProjects { try catalog.delete(id) }
                    selectedProjects = []; selectingProjects = false
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: { Text("This removes the selected projects and their app-owned media.") }
        .safeAreaInset(edge: .bottom) {
            if selectingProjects {
                Button("Delete selected (\(selectedProjects.count))", role: .destructive) { showingBulkDelete = true }
                    .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
                    .background(VizDesignMetrics.controlSurface, in: RoundedRectangle(cornerRadius: 14))
                    .disabled(selectedProjects.isEmpty).padding(.horizontal, 20).padding(.vertical, 8)
            }
        }
        .accessibilityIdentifier("projects.home")
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: -2) {
                Text("viz").font(.system(size: 36, weight: .black, design: .rounded)).tracking(-2.5)
                    .accessibilityIdentifier("projects.title")
                Text("YOUR VIDEO STUDIO").font(.system(size: 9, weight: .semibold)).tracking(1.8)
                    .foregroundStyle(VizDesignMetrics.secondaryText)
            }
            Spacer()
            Menu {
                Button("Photos", systemImage: "photo.on.rectangle") { pickingPhotos = true }
                Button("Files", systemImage: "folder") { pickingFiles = true }
                    .accessibilityIdentifier("projects.importFiles")
            } label: {
                Label("New project", systemImage: "plus")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.black)
                    .padding(.horizontal, 16).frame(minHeight: 48)
                    .background(VizDesignMetrics.accent, in: Capsule())
            }
            .disabled(creatingProject).accessibilityLabel("New project")
            .accessibilityIdentifier("projects.import")
        }
        .frame(minHeight: 64)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "rectangle.stack").font(.system(size: 42, weight: .ultraLight))
                .foregroundStyle(VizDesignMetrics.accent).accessibilityHidden(true)
            Text("A little footage. A new story.").font(.title2.weight(.semibold)).multilineTextAlignment(.center)
            Text("Start a project with your photos or videos.\nYour edits will be kept here.")
                .font(.subheadline).foregroundStyle(VizDesignMetrics.secondaryText).multilineTextAlignment(.center)
        }
        .padding(28).frame(maxWidth: .infinity, minHeight: 300)
        .background(VizDesignMetrics.controlSurface, in: RoundedRectangle(cornerRadius: 24))
        .accessibilityIdentifier("projects.emptyState")
    }

    private var projectSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !selectingProjects {
                HStack {
                    Text("Your projects").font(.title2.weight(.semibold))
                    Spacer()
                    Text("\(entries.count)").font(.caption.monospacedDigit()).foregroundStyle(VizDesignMetrics.secondaryText)
                }.padding(.top, 16).padding(.bottom, 8)
            }
            if selectingProjects {
                HStack {
                    Text("\(selectedProjects.count) selected")
                    Spacer()
                    Button("Select all") { selectedProjects = Set(entries.map(\.id)) }
                    Button("Done") { selectingProjects = false; selectedProjects = [] }
                }.font(.subheadline).frame(minHeight: 44)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 20) {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 8) {
                        projectCard(entry)
                        Text(projectDate(entry)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Text(projectSummary(for: entry)).font(.caption2).foregroundStyle(VizDesignMetrics.secondaryText).lineLimit(1)
                    }
                }
            }
        }
    }

    private func projectCard(_ entry: VizProjectCatalog.Entry) -> some View {
        ZStack(alignment: .topTrailing) {
            Button {
                if selectingProjects {
                    if selectedProjects.contains(entry.id) { selectedProjects.remove(entry.id) }
                    else { selectedProjects.insert(entry.id) }
                } else { open(entry) }
            } label: {
                ProjectPoster(directory: catalog.directory(for: entry.id), kind: .wide)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selectedProjects.contains(entry.id) ? VizDesignMetrics.accent : VizDesignMetrics.hairline, lineWidth: selectedProjects.contains(entry.id) ? 2 : 0.5))
                    .overlay(alignment: .topLeading) {
                        if selectingProjects {
                            Image(systemName: selectedProjects.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                                .font(.title3).foregroundStyle(selectedProjects.contains(entry.id) ? VizDesignMetrics.accent : .white)
                                .padding(12)
                        }
                    }
            }
            .buttonStyle(VizPressStyle())
            .contextMenu {
                Button("Open", systemImage: "arrow.up.right") { open(entry) }
                Button("Duplicate", systemImage: "plus.square.on.square") { perform { _ = try catalog.duplicate(entry.id) } }
                Button("Select", systemImage: "checkmark.circle") { selectingProjects = true; selectedProjects.insert(entry.id) }
                Button("Delete", systemImage: "trash", role: .destructive) { deleting = entry; showingDelete = true }
            }
            .accessibilityLabel("Project from \(projectDate(entry)), \(projectSummary(for: entry))")
            .accessibilityIdentifier("projects.open.\(entry.id.uuidString)")
            if !selectingProjects {
                Menu {
                    Button("Duplicate", systemImage: "plus.square.on.square") { perform { _ = try catalog.duplicate(entry.id) } }
                    Button("Select", systemImage: "checkmark.circle") { selectingProjects = true; selectedProjects.insert(entry.id) }
                    Button("Delete", systemImage: "trash", role: .destructive) { deleting = entry; showingDelete = true }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white).frame(width: 44, height: 44)
                        .background(.black.opacity(0.72), in: Circle())
                }
                .padding(6).accessibilityLabel("Project options")
                .accessibilityIdentifier("projects.options.\(entry.id.uuidString)")
            }
        }
    }

    private func projectSummary(for entry: VizProjectCatalog.Entry) -> String {
        guard let project = try? TimelineProjectStore(directory: catalog.directory(for: entry.id)).load() else { return "0 clips" }
        let clips = project.clips.count
        let seconds = project.clips.reduce(0) { $0 + $1.timelineDuration.seconds }
        let count = clips == 1 ? "1 clip" : "\(clips) clips"
        return "\(count) · \(seconds >= 60 ? String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60) : String(format: "%.0fs", seconds))"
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
        .aspectRatio(4.0 / 5.0, contentMode: .fit)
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
