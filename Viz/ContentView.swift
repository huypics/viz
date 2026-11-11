import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
import ImageIO

struct ImportedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return ImportedMovie(url: copy)
        }
    }
}

struct ContentView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var projects = ProjectStore.load()
    @State private var selected: VideoProject?
    @State private var photosItem: PhotosPickerItem?
    @State private var showPhotos = false
    @State private var showFiles = false
    @State private var projectToDelete: VideoProject?
    @State private var selectingProjects = false
    @State private var selectedProjectIDs: Set<UUID> = []
    @State private var confirmBatchDelete = false
    @State private var errorMessage: String?
    @State private var isImporting = false

    var body: some View {
        NavigationStack {
            ZStack {
                VizDesign.canvas.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: VizSpacing.s16) {
                        homeHeader
                        if !selectingProjects { newProjectActions }
                        if isImporting { ProgressView { Text("Importing media…", tableName: "Viz24") }.tint(VizDesign.accent) }
                        Text("Recent projects").font(VizTypography.sectionHeading).foregroundStyle(VizColors.textPrimary)
                        if projects.isEmpty {
                            VizComponents.EmptyState(symbol: "film", title: "Your story starts here", message: "Import a video or photo to start editing.")
                        } else {
                            projectGrid
                        }
                    }.padding(VizTheme.screenMargin)
                        .frame(maxWidth: 1000)
                        .frame(maxWidth: .infinity)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if selectingProjects && !selectedProjectIDs.isEmpty {
                    Button(role: .destructive) { confirmBatchDelete = true } label: {
                        Label("\(String(localized: "Delete selected projects", table: "Viz23")) (\(selectedProjectIDs.count))", systemImage: "trash")
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(VizButtonStyles.Destructive())
                    .background(VizColors.backgroundPrimary)
                    .padding(.horizontal, VizSpacing.s16)
                }
            }
            .foregroundStyle(VizDesign.primaryText)
            .navigationDestination(item: $selected) { EditorView(project: $0) }
            .photosPicker(isPresented: $showPhotos, selection: $photosItem, matching: .any(of: [.videos, .images]),
                          preferredItemEncoding: .current)
            .confirmationDialog("Delete Project?", isPresented: Binding(get: { projectToDelete != nil }, set: { if !$0 { projectToDelete = nil } }), titleVisibility: .visible) {
                Button("Delete Project", role: .destructive) {
                    guard let project = projectToDelete else { return }
                    do { try ProjectStore.delete(project); projects = ProjectStore.load() }
                    catch { errorMessage = error.localizedDescription }
                    projectToDelete = nil
                }
            } message: { Text("This project and its imported media will be removed from Viz.") }
            .confirmationDialog(String(localized: "Delete selected projects?", table: "Viz23"), isPresented: $confirmBatchDelete, titleVisibility: .visible) {
                Button("\(String(localized: "Delete selected projects", table: "Viz23")) (\(selectedProjectIDs.count))", role: .destructive) {
                    for project in projects where selectedProjectIDs.contains(project.id) {
                        do { try ProjectStore.delete(project) }
                        catch { errorMessage = error.localizedDescription }
                    }
                    projects = ProjectStore.load()
                    selectedProjectIDs.removeAll()
                    selectingProjects = false
                }
            } message: { Text("Imported media in these Viz projects will be deleted. Original videos in Photos and Files are unaffected.", tableName: "Viz23") }
            .onAppear(perform: loadProjectsAndDebugRoute)
            .fileImporter(isPresented: $showFiles, allowedContentTypes: [.movie, .video, .mpeg4Movie, .image]) { result in
                switch result {
                case .success(let url):
                    let scoped = url.startAccessingSecurityScopedResource()
                    Task {
                        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true { await importImage(url) }
                        else { await importVideo(url) }
                        if scoped { url.stopAccessingSecurityScopedResource() }
                    }
                case .failure(let error): errorMessage = error.localizedDescription
                }
            }
            .onChange(of: photosItem) { _, item in
                guard let item else { return }
                Task {
                    do {
                        if let movie = try await item.loadTransferable(type: ImportedMovie.self) {
                            await importVideo(movie.url, moveSource: true)
                        } else if let data = try await item.loadTransferable(type: Data.self) {
                            let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                            let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
                            try data.write(to: temporary, options: .atomic)
                            await importImage(temporary, moveSource: true)
                        } else { throw ImportError.unavailable }
                    } catch { errorMessage = error.localizedDescription }
                    photosItem = nil
                }
            }
            .alert("Viz", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
        .tint(.mint)
    }

    private func importVideo(_ url: URL, moveSource: Bool = false) async {
        isImporting = true
        defer { isImporting = false }
        do {
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite && duration > 0 else { throw ImportError.unavailable }
            let decodable = await Task.detached(priority: .userInitiated) { () async -> Bool in
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.maximumSize = CGSize(width: 160, height: 160)
                return (try? await VideoFrameGenerator.image(generator, at: CMTime(seconds: min(0.5, duration / 2), preferredTimescale: 600))) != nil
            }.value
            guard decodable else { throw ImportError.unsupported }
            var project = try await ProjectStore.importVideo(url, duration: duration, moveSource: moveSource)
            if moveSource { project.title = "Video " + Date.now.formatted(date: .abbreviated, time: .shortened); try ProjectStore.save(project) }
            projects = ProjectStore.load()
            selected = project
        } catch {
            if moveSource { try? FileManager.default.removeItem(at: url) }
            errorMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    private func importImage(_ url: URL, moveSource: Bool = false) async {
        isImporting = true
        defer { isImporting = false }
        do {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 else { throw ImportError.unavailable }
            let project = try await ProjectStore.importImage(url, moveSource: moveSource)
            projects = ProjectStore.load()
            selected = project
        } catch {
            if moveSource { try? FileManager.default.removeItem(at: url) }
            errorMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    private func timecode(_ seconds: Double) -> String {
        let value = Int(max(0, seconds.rounded()))
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    private func thumbnailURL(for project: VideoProject) -> URL {
        if let item = project.mainTrack?.first { return ProjectStore.mediaURL(for: project, item: item) }
        return ProjectStore.mediaURL(for: project)
    }
    private var projectGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: VizSpacing.s12),
                            count: horizontalSizeClass == .regular ? 3 : 2)
        return LazyVGrid(columns: columns, spacing: VizSpacing.s12) {
            ForEach(projects) { project in projectCard(project) }
        }
    }
    private var homeHeader: some View {
        HStack {
            if selectingProjects {
                Button(String(localized: "Cancel", table: "Viz23")) { selectingProjects = false; selectedProjectIDs.removeAll() }
                    .buttonStyle(VizButtonStyles.Tertiary())
                Spacer()
                Text(selectedCountText).font(VizTypography.label)
                Spacer()
                Button(String(localized: "Select All", table: "Viz23")) { selectedProjectIDs = Set(projects.map(\.id)) }
                    .buttonStyle(VizButtonStyles.Tertiary())
            } else {
                Text("viz").font(.system(size: 38, weight: .black, design: .rounded)).tracking(-3)
                Spacer()
                Image(systemName: "sparkle").font(.title3).foregroundStyle(VizColors.accent)
            }
        }.padding(.top, VizSpacing.s8)
    }
    private var newProjectActions: some View {
        VStack(spacing: VizSpacing.s4) {
            Button { showPhotos = true } label: { Label("New Project", systemImage: "plus") }
                .buttonStyle(VizButtonStyles.Primary())
            Button { showFiles = true } label: { Label("Import from Files", systemImage: "folder") }
                .buttonStyle(VizButtonStyles.Tertiary())
                .foregroundStyle(VizColors.textSecondary)
                .frame(maxWidth: .infinity)
        }
    }
    private func projectCard(_ project: VideoProject) -> some View {
        Button {
            if selectingProjects {
                if !selectedProjectIDs.insert(project.id).inserted { selectedProjectIDs.remove(project.id) }
            } else { selected = project }
        } label: {
            GeometryReader { geometry in
                RecentThumbnail(url: thumbnailURL(for: project))
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom)
                            .frame(height: geometry.size.height * 0.40)
                    }
                    .overlay(alignment: .bottom) {
                        HStack(alignment: .bottom, spacing: VizSpacing.s4) {
                            Text(project.lastEditedAt ?? project.createdAt, format: .dateTime.month(.abbreviated).day())
                                .lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: VizSpacing.s4)
                            Text(timecode(project.playbackDuration)).monospacedDigit().lineLimit(1)
                        }
                        .font(VizTypography.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(VizSpacing.s12)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: VizCorners.card))
                    .overlay(alignment: .topTrailing) {
                        if selectingProjects {
                            Image(systemName: selectedProjectIDs.contains(project.id) ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 25, weight: .medium))
                                .foregroundStyle(selectedProjectIDs.contains(project.id) ? VizColors.accent : .white)
                                .padding(VizSpacing.s8)
                        }
                    }
            }
            .aspectRatio(4.0 / 5.0, contentMode: .fit)
            .contentShape(RoundedRectangle(cornerRadius: VizCorners.card))
        }.buttonStyle(.plain)
            .contextMenu {
                Button { selectingProjects = true; selectedProjectIDs = [project.id] } label: {
                    Label(String(localized: "Select", table: "Viz23"), systemImage: "checkmark.circle")
                }
                Button {
                    do { _ = try ProjectStore.duplicate(project); projects = ProjectStore.load() }
                    catch { errorMessage = error.localizedDescription }
                } label: { Label(String(localized: "Duplicate", table: "Viz23"), systemImage: "plus.square.on.square") }
                Button(role: .destructive) { projectToDelete = project } label: {
                    Label { Text("Delete Project").foregroundStyle(.red) }
                          icon: { Image(systemName: "trash").foregroundStyle(.red) }
                }.tint(.red)
            }
    }
    private func loadProjectsAndDebugRoute() {
        projects = ProjectStore.load()
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-VizUIFixtureCreate") { return }
        if arguments.contains("-VizHomeOdd"), projects.count >= 3 { projects = Array(projects.prefix(3)) }
        if arguments.contains("-VizUIScreen"),
           let screen = arguments.last,
           !["home", "source", "files", "delete", "multiselect"].contains(screen) {
            if let marker = arguments.firstIndex(of: "-VizUIProject"), arguments.indices.contains(marker + 1) {
                let wantedID = arguments[marker + 1]
                selected = projects.first { $0.id.uuidString == wantedID } ?? projects.first
            } else { selected = projects.first }
        } else if arguments.last == "source" { showPhotos = true }
        else if arguments.last == "files" { showFiles = true }
        else if arguments.last == "delete" { projectToDelete = projects.first }
        else if arguments.last == "multiselect", let first = projects.first {
            selectingProjects = true; selectedProjectIDs = [first.id]
        }
        #endif
    }
    private var selectedCountText: String {
        "\(selectedProjectIDs.count) " + String(localized: "selected", table: "Viz23")
    }
}

enum ImportError: LocalizedError { case unavailable, unsupported
    var errorDescription: String? {
        switch self {
        case .unavailable: "This video could not be opened."
        case .unsupported: "This device cannot decode this video's format. Convert it to a compatible H.264 or HEVC video before importing."
        }
    }
}

struct RecentThumbnail: View {
    let url: URL
    @State private var image: UIImage?
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Rectangle().fill(VizColors.surfaceElevated)
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                } else {
                    Image(systemName: "film").font(.system(size: 28, weight: .light))
                        .foregroundStyle(VizColors.textTertiary)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .task {
            guard image == nil, FileManager.default.fileExists(atPath: url.path) else { return }
            if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true {
                image = UIImage(contentsOfFile: url.path)
                return
            }
            let data = await Task.detached(priority: .utility) { () async -> Data? in
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 160, height: 160)
                guard let cg = try? await VideoFrameGenerator.image(generator, at: .zero) else { return nil }
                let bytes = NSMutableData()
                guard let destination = CGImageDestinationCreateWithData(bytes, "public.jpeg" as CFString, 1, nil) else { return nil }
                CGImageDestinationAddImage(destination, cg, nil)
                return CGImageDestinationFinalize(destination) ? bytes as Data : nil
            }.value
            if let data { image = UIImage(data: data) }
        }
    }
}
