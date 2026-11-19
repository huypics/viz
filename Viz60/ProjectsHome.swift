import SwiftUI
import AVFoundation

/// A media-first project browser. Project identity always travels with the
/// selected catalog entry into the editor.
struct ProjectsHome: View {
    let editorRouteChanged: (Bool) -> Void
    private let catalog = VizProjectCatalog()
    @State private var entries: [VizProjectCatalog.Entry] = []
    @State private var search = ""
    @State private var searchPresented = false
    @State private var sortByName = false
    @State private var creating = false
    @State private var creatingProject = false
    @State private var renaming: VizProjectCatalog.Entry?
    @State private var deleting: VizProjectCatalog.Entry?
    @State private var showingDelete = false
    @State private var opening: VizProjectCatalog.Entry?
    @AppStorage("viz.lastProjectID") private var lastProjectID = ""
    @State private var error: String?

    init(editorRouteChanged: @escaping (Bool) -> Void = { _ in }) {
        self.editorRouteChanged = editorRouteChanged
    }

    private var visible: [VizProjectCatalog.Entry] {
        let filtered = search.isEmpty ? entries : entries.filter { $0.name.localizedCaseInsensitiveContains(search) }
        return sortByName ? filtered.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } : filtered
    }
    private var recent: VizProjectCatalog.Entry? {
        if let last = entries.first(where: { $0.id.uuidString == lastProjectID && hasMedia($0) }) { return last }
        return entries.first(where: hasMedia)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VizDesignMetrics.sectionGap) {
                header
                if entries.isEmpty {
                    emptyState
                } else {
                    if let recent, hasMedia(recent) { continueEditing(recent) }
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
        .onAppear(perform: refresh)
        .navigationDestination(item: $opening) { entry in
            TimelineEditorView(directory: catalog.directory(for: entry.id), projectID: entry.id)
                .toolbar(.visible, for: .navigationBar)
                .onAppear { editorRouteChanged(true) }
                .onDisappear { editorRouteChanged(false); creatingProject = false }
        }
        .sheet(isPresented: $creating) {
            ProjectCreateSheet(create: { name in try catalog.create(name: name) }) { entry in
                refresh()
                open(entry)
            }
        }
        .sheet(item: $renaming) { entry in
            ProjectRenameSheet(entry: entry) { name in
                try catalog.rename(entry.id, to: name)
                refresh()
            }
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
        .accessibilityIdentifier("projects.home")
    }

    private var header: some View {
        HStack(spacing: 12) {
            if searchPresented {
                HStack(spacing: 9) {
                    Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .medium))
                        .foregroundStyle(VizDesignMetrics.secondaryText)
                    TextField("Search projects", text: $search)
                        .font(.system(size: 17, weight: .regular, design: .rounded))
                        .autocorrectionDisabled().accessibilityIdentifier("projects.search")
                    Button { search = ""; searchPresented = false } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }.accessibilityLabel("Close search")
                }
                .padding(.horizontal, 12).frame(height: 44)
                .background(VizDesignMetrics.controlSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                Text("Projects")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .tracking(-0.45)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("projects.title")
                Spacer(minLength: 4)
                if !entries.isEmpty {
                    VizHeaderIconButton(symbol: "magnifyingglass", label: "Search projects", id: "projects.search.open") {
                        withAnimation(VizDesignMetrics.quickMotion) { searchPresented = true }
                    }
                    Button { guard !creatingProject else { return }; creating = true }
                        label: {
                            VizIcon.add.image.resizable().scaledToFit().frame(width: 20, height: 20)
                                .foregroundStyle(Color.black)
                                .frame(width: 44, height: 44)
                                .background(VizDesignMetrics.accent, in: Circle())
                        }
                        .buttonStyle(.plain).disabled(creatingProject)
                        .accessibilityLabel("New project").accessibilityIdentifier("projects.new")
                }
            }
        }
        .frame(height: 48)
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 64)
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(VizDesignMetrics.mediaWell)
                    .frame(width: 92, height: 112)
                VizIcon.film.image.resizable().scaledToFit().frame(width: 35, height: 35)
                    .foregroundStyle(.white.opacity(0.82))
                Circle().fill(VizDesignMetrics.accent).frame(width: 25, height: 25)
                    .overlay(VizIcon.add.image.resizable().scaledToFit().frame(width: 12, height: 12).foregroundStyle(.black))
                    .offset(x: 38, y: 47)
            }
            .accessibilityHidden(true)
            Text("A new video starts here")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .tracking(-0.2).padding(.top, 22)
            Text("Create a project and bring in your clips.")
                .font(.system(size: 14, weight: .regular, design: .rounded))
                .foregroundStyle(VizDesignMetrics.secondaryText).padding(.top, 6)
            Button { guard !creatingProject else { return }; creating = true } label: {
                HStack(spacing: 9) {
                    VizIcon.add.image.resizable().scaledToFit().frame(width: 17, height: 17)
                    Text("New project").font(.system(size: 15, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 20).frame(height: 48)
                .background(VizDesignMetrics.accent, in: Capsule())
            }
            .buttonStyle(VizPressStyle())
            .padding(.top, 22)
            .accessibilityIdentifier("projects.new")
            Spacer(minLength: 64)
        }
        .frame(maxWidth: .infinity, minHeight: 420)
    }

    private func continueEditing(_ entry: VizProjectCatalog.Entry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PICK UP WHERE YOU LEFT OFF")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(1.05).foregroundStyle(VizDesignMetrics.secondaryText)
                Spacer()
                Text("RECENT").font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.8).foregroundStyle(VizDesignMetrics.secondaryText)
            }
            Button { open(entry) } label: {
                ZStack(alignment: .bottomLeading) {
                    ProjectPoster(directory: catalog.directory(for: entry.id), kind: .wide)
                    LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
                    HStack(alignment: .bottom, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.name).font(.system(size: 17, weight: .semibold, design: .rounded))
                                .lineLimit(1).foregroundStyle(.white)
                            Text(duration(for: entry)).font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.78))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(.black)
                            .frame(width: 34, height: 34).background(VizDesignMetrics.accent, in: Circle())
                    }
                    .padding(15)
                    HStack(spacing: 6) {
                        VizIcon.play.image.resizable().scaledToFit().frame(width: 10, height: 10)
                        Text("CONTINUE").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(0.7)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 7)
                    .background(.black.opacity(0.38), in: Capsule())
                    .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .frame(height: 145).clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(.white.opacity(0.08), lineWidth: 1))
            }
            .buttonStyle(VizPressStyle()).accessibilityIdentifier("projects.continue")
        }
    }

    private var projectSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("All projects").font(.system(size: 19, weight: .semibold, design: .rounded))
                    .tracking(-0.25).accessibilityAddTraits(.isHeader)
                Text("\(visible.count)").font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(VizDesignMetrics.secondaryText)
                Spacer()
                Menu {
                    Button("Recently edited", systemImage: "clock") { sortByName = false }
                        .accessibilityIdentifier("projects.sort.recent")
                    Button("Name", systemImage: "textformat") { sortByName = true }
                        .accessibilityIdentifier("projects.sort.name")
                } label: {
                    HStack(spacing: 5) {
                        Text(sortByName ? "Name" : "Recent")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                        Image(systemName: "arrow.up.arrow.down").font(.system(size: 11, weight: .medium))
                    }.foregroundStyle(VizDesignMetrics.secondaryText).frame(minHeight: 40)
                }
                .accessibilityLabel("Sort projects")
                .accessibilityIdentifier("projects.sort")
            }
            if visible.isEmpty {
                Text("No projects match that search.")
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundStyle(VizDesignMetrics.secondaryText).frame(maxWidth: .infinity).padding(.top, 24)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 13), GridItem(.flexible(), spacing: 13)], spacing: 21) {
                    ForEach(visible) { entry in projectCard(entry) }
                }
            }
        }
    }

    private func projectCard(_ entry: VizProjectCatalog.Entry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                Button { open(entry) } label: {
                    ProjectPoster(directory: catalog.directory(for: entry.id), kind: .portrait)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(VizDesignMetrics.hairline, lineWidth: 1))
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(VizPressStyle())
                .accessibilityLabel("Edit \(entry.name)")
                .accessibilityIdentifier("projects.open.\(entry.id.uuidString)")
                projectActions(entry).padding(8).zIndex(1)
            }
            Text(entry.name)
                .font(.system(size: 15, weight: .semibold, design: .rounded)).tracking(-0.12)
                .lineLimit(1).accessibilityIdentifier("projects.name.\(entry.id.uuidString)")
            HStack(spacing: 5) {
                Text(entry.modified, style: .relative).lineLimit(1)
                Spacer(minLength: 2)
                if hasMedia(entry) {
                    Image(systemName: "play.rectangle").font(.system(size: 10, weight: .medium))
                    Text(duration(for: entry)).monospacedDigit()
                }
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(VizDesignMetrics.secondaryText)
        }
    }

    private func projectActions(_ entry: VizProjectCatalog.Entry) -> some View {
        Menu {
            Button("Edit", systemImage: "pencil") { open(entry) }
            Button("Rename", systemImage: "text.cursor") { renaming = entry }
            Button("Duplicate", systemImage: "plus.square.on.square") { perform { _ = try catalog.duplicate(entry.id) } }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = entry; showingDelete = true }
        } label: {
            VizIcon.more.image.resizable().scaledToFit().frame(width: 17, height: 17)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
                .contentShape(Circle())
        }
        .accessibilityLabel("Options for \(entry.name)")
        .accessibilityIdentifier("projects.options.\(entry.id.uuidString)")
    }

    private func hasMedia(_ entry: VizProjectCatalog.Entry) -> Bool {
        (try? TimelineProjectStore(directory: catalog.directory(for: entry.id)).load().clips.isEmpty) == false
    }
    private func duration(for entry: VizProjectCatalog.Entry) -> String {
        guard let project = try? TimelineProjectStore(directory: catalog.directory(for: entry.id)).load() else { return "" }
        let value = project.clips.reduce(0) { $0 + $1.timelineDuration.seconds }
        return value >= 60 ? String(format: "%d:%02d", Int(value) / 60, Int(value) % 60) : String(format: "%.0fs", value)
    }
    private func refresh() { do { entries = try catalog.list() } catch { self.error = error.localizedDescription } }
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
        .aspectRatio(kind == .portrait ? 0.79 : 2.15, contentMode: kind == .portrait ? .fit : .fill)
        .task(id: directory) { await loadPoster() }
        .accessibilityHidden(true)
    }

    private var posterEmpty: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.10, green: 0.12, blue: 0.14), Color(red: 0.055, green: 0.065, blue: 0.075)], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 8) {
                VizIcon.film.image.resizable().scaledToFit().frame(width: 25, height: 25)
                    .foregroundStyle(.white.opacity(0.52))
                Text("ADD VIDEO").font(.system(size: 8, weight: .semibold, design: .rounded)).tracking(0.9)
                    .foregroundStyle(.white.opacity(0.42))
            }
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

private struct ProjectCreateSheet: View {
    let create: (String) throws -> VizProjectCatalog.Entry
    let created: (VizProjectCatalog.Entry) -> Void
    @State private var name = ""
    @State private var error: String?
    @State private var isCreating = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Project name", text: $name).autocorrectionDisabled().accessibilityIdentifier("projects.create.name")
            }
            .navigationTitle("New project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        guard !isCreating else { return }; isCreating = true
                        do { let entry = try create(name); dismiss(); created(entry) }
                        catch { isCreating = false; self.error = error.localizedDescription }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isCreating)
                    .accessibilityIdentifier("projects.create.confirm")
                }
            }
            .alert("Unable to create project", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct ProjectRenameSheet: View {
    let entry: VizProjectCatalog.Entry
    let save: (String) throws -> Void
    @State private var name: String
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    init(entry: VizProjectCatalog.Entry, save: @escaping (String) throws -> Void) {
        self.entry = entry; self.save = save; _name = State(initialValue: entry.name)
    }
    var body: some View {
        NavigationStack {
            Form {
                TextField("Project name", text: $name).autocorrectionDisabled().accessibilityIdentifier("projects.rename.name")
            }
            .navigationTitle("Rename project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { do { try save(name); dismiss() } catch { self.error = error.localizedDescription } }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("projects.rename.save")
                }
            }
            .alert("Unable to rename", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
        .presentationDetents([.medium, .large])
    }
}
