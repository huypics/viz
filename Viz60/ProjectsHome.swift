import SwiftUI
import AVFoundation

/// Project folders are separate from the existing single-timeline store.
struct ProjectsHome: View {
    private let catalog = VizProjectCatalog()
    @State private var entries: [VizProjectCatalog.Entry] = []
    @State private var search = ""
    @State private var sortByName = false
    @State private var creating = false
    @State private var renaming: VizProjectCatalog.Entry?
    @State private var deleting: VizProjectCatalog.Entry?
    @State private var showingDelete = false
    @State private var opening: VizProjectCatalog.Entry?
    @AppStorage("viz.lastProjectID") private var lastProjectID = ""
    @State private var error: String?
    private var visible: [VizProjectCatalog.Entry] {
        let matches = search.isEmpty ? entries : entries.filter { $0.name.localizedCaseInsensitiveContains(search) }
        return sortByName ? matches.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } : matches
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Projects").font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Your stories, in progress").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Button { creating = true } label: {
                    Label { Text("New project") } icon: { VizIcon.add.image.resizable().scaledToFit().frame(width: 18, height: 18) }
                        .font(.subheadline.weight(.semibold))
                }.buttonStyle(.borderedProminent).tint(VizWorkspaceStyle.accent)
                    .accessibilityIdentifier("projects.new")
            }
            if entries.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    VizIcon.film.image.resizable().scaledToFit().frame(width: 38, height: 38).foregroundStyle(VizWorkspaceStyle.accent)
                    Text("Make something worth keeping").font(.headline)
                    Text("Start a project, then add your videos and photos.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.frame(maxWidth: .infinity)
                Spacer()
            } else {
                if let recent = entries.first(where: { $0.id.uuidString == lastProjectID }) {
                    Button { open(recent) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "play.fill").font(.caption).foregroundStyle(.black)
                                .frame(width: 34, height: 34).background(VizWorkspaceStyle.accent, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Continue editing").font(.subheadline.weight(.semibold))
                                Text(recent.name).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                        }.padding(12).background(VizWorkspaceStyle.surface, in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(.plain).accessibilityIdentifier("projects.continue")
                }
                HStack(spacing: 9) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search projects", text: $search).autocorrectionDisabled()
                        .accessibilityIdentifier("projects.search")
                }.padding(.horizontal, 12).frame(height: 44)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                HStack {
                    Text("Your projects").font(.subheadline.weight(.semibold))
                    Spacer()
                    Menu {
                        Button("Recently edited") { sortByName = false }
                        Button("Name") { sortByName = true }
                    } label: {
                        Text(sortByName ? "Name" : "Recent")
                            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            .frame(minHeight: 44)
                    }.accessibilityLabel("Sort projects").accessibilityIdentifier("projects.sort")
                }
                ScrollView {
                    if visible.isEmpty {
                        Text("No projects match your search")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity).padding(.top, 48)
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 20) {
                        ForEach(visible) { entry in
                            VStack(alignment: .leading, spacing: 8) {
                                Button { open(entry) } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        ProjectThumbnail(directory: catalog.directory(for: entry.id))
                                        Text(entry.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(ProjectCardPressStyle()).accessibilityIdentifier("projects.open.\(entry.id.uuidString)")
                                HStack {
                                    Text(entry.modified, style: .relative).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    Spacer(minLength: 0)
                                    Menu {
                                        Button("Edit", systemImage: "pencil") { open(entry) }
                                        Button("Rename") { renaming = entry }
                                        Button("Duplicate") { perform { _ = try catalog.duplicate(entry.id) } }
                                        Button("Delete", role: .destructive) { deleting = entry; showingDelete = true }
                                    } label: { VizIcon.more.image.resizable().scaledToFit().frame(width: 20, height: 20).frame(width: 44, height: 44).contentShape(Rectangle()) }
                                        .accessibilityLabel("Options for \(entry.name)")
                                        .accessibilityIdentifier("projects.options.\(entry.id.uuidString)")
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VizWorkspaceStyle.background).navigationTitle("Viz").navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refresh)
        .navigationDestination(item: $opening) { item in
            TimelineEditorView(directory: catalog.directory(for: item.id), projectID: item.id)
        }
        .sheet(isPresented: $creating) {
            ProjectCreateSheet { name in
                let entry = try catalog.create(name: name)
                refresh()
                return entry
            } created: { entry in
                open(entry)
            }
        }
        .sheet(item: $renaming) { entry in
            ProjectRenameSheet(entry: entry) { name in
                try catalog.rename(entry.id, to: name)
                refresh()
            }
        }
        .alert("Delete project?", isPresented: $showingDelete) {
            Button("Cancel", role: .cancel) { deleting = nil }
            Button("Delete", role: .destructive) { if let entry = deleting { perform { try catalog.delete(entry.id) } }; deleting = nil }
        } message: { Text("This removes this project's app-owned media and edits. Other projects and original files are not changed.") }
        .alert("Unable to open projects", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }
    private func refresh() { do { entries = try catalog.list() } catch { self.error = error.localizedDescription } }
    private func open(_ entry: VizProjectCatalog.Entry) { lastProjectID = entry.id.uuidString; opening = entry }
    private func perform(_ action: () throws -> Void) { do { try action(); refresh() } catch { self.error = error.localizedDescription } }
}

private struct ProjectCreateSheet: View {
    let create: (String) throws -> VizProjectCatalog.Entry
    let created: (VizProjectCatalog.Entry) -> Void
    @State private var name = ""
    @State private var error: String?
    @State private var creating = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                TextField("Project name", text: $name)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("projects.create.name")
            }
            .navigationTitle("New project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        guard !creating else { return }
                        creating = true
                        do { let entry = try create(name); dismiss(); created(entry) }
                        catch { creating = false; self.error = error.localizedDescription }
                    }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || creating)
                        .accessibilityIdentifier("projects.create.confirm")
                }
            }
            .alert("Unable to create project", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }.presentationDetents([.medium, .large])
    }
}

private struct ProjectThumbnail: View {
    let directory: URL
    @State private var image: UIImage?
    @State private var durationLabel = ""
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                VizWorkspaceStyle.surface
                if let image { Image(uiImage: image).resizable().scaledToFill().frame(width: geometry.size.width, height: geometry.size.height).clipped() }
                else { VizIcon.film.image.resizable().scaledToFit().frame(width: 30, height: 30).foregroundStyle(.secondary) }
                if !durationLabel.isEmpty {
                    Text(durationLabel).font(.caption2.monospacedDigit().weight(.medium)).padding(.horizontal, 7).padding(.vertical, 4)
                        .background(.black.opacity(0.65), in: Capsule()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(8)
                }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipShape(RoundedRectangle(cornerRadius: 12))
        }.aspectRatio(4 / 3, contentMode: .fit)
            .accessibilityHidden(true)
            .task(id: directory) {
                guard let project = try? TimelineProjectStore(directory: directory).load() else { return }
                let seconds = project.clips.reduce(0) { $0 + $1.timelineDuration.seconds }
                if seconds.isFinite, seconds > 0 {
                    durationLabel = seconds >= 60 ? String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60) : String(format: "%.1fs", seconds)
                }
                guard let clip = project.clips.first, clip.filename == URL(fileURLWithPath: clip.filename).lastPathComponent else { return }
                let asset = AVURLAsset(url: directory.appendingPathComponent(clip.filename))
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 192, height: 216)
                guard let frame = try? await generator.image(at: clip.start.time), !Task.isCancelled else { return }
                image = UIImage(cgImage: frame.image)
            }
    }
}

private struct ProjectCardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.82), value: configuration.isPressed)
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
                TextField("Project name", text: $name)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("projects.rename.name")
            }
            .navigationTitle("Rename project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do { try save(name); dismiss() } catch { self.error = error.localizedDescription }
                    }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("projects.rename.save")
                }
            }
            .alert("Unable to rename", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }.presentationDetents([.medium, .large])
    }
}
