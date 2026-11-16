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
    @State private var newlyCreated: VizProjectCatalog.Entry?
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
                TextField("Search projects", text: $search).textFieldStyle(.roundedBorder).accessibilityIdentifier("projects.search")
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
                                NavigationLink {
                                    TimelineEditorView(directory: catalog.directory(for: entry.id), projectID: entry.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        ProjectThumbnail(directory: catalog.directory(for: entry.id))
                                        Text(entry.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityIdentifier("projects.open.\(entry.id.uuidString)")
                                HStack {
                                    Text(entry.modified, style: .relative).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    Spacer(minLength: 0)
                                    Menu {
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
        .navigationDestination(item: $newlyCreated) { item in
            TimelineEditorView(directory: catalog.directory(for: item.id), projectID: item.id)
        }
        .sheet(isPresented: $creating) {
            ProjectCreateSheet { name in
                let entry = try catalog.create(name: name)
                refresh()
                return entry
            } created: { entry in
                newlyCreated = entry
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
    private func perform(_ action: () throws -> Void) { do { try action(); refresh() } catch { self.error = error.localizedDescription } }
}

private struct ProjectCreateSheet: View {
    let create: (String) throws -> VizProjectCatalog.Entry
    let created: (VizProjectCatalog.Entry) -> Void
    @State private var name = ""
    @State private var error: String?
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
                        do { let entry = try create(name); dismiss(); created(entry) }
                        catch { self.error = error.localizedDescription }
                    }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                VizWorkspaceStyle.surface
                if let image { Image(uiImage: image).resizable().scaledToFill().frame(width: geometry.size.width, height: geometry.size.height).clipped() }
                else { VizIcon.film.image.resizable().scaledToFit().frame(width: 30, height: 30).foregroundStyle(.secondary) }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipShape(RoundedRectangle(cornerRadius: 12))
        }.aspectRatio(4 / 3, contentMode: .fit)
            .accessibilityHidden(true)
            .task(id: directory) {
                guard let project = try? TimelineProjectStore(directory: directory).load(),
                      let clip = project.clips.first, clip.filename == URL(fileURLWithPath: clip.filename).lastPathComponent else { return }
                let asset = AVURLAsset(url: directory.appendingPathComponent(clip.filename))
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 192, height: 216)
                guard let frame = try? await generator.image(at: clip.start.time), !Task.isCancelled else { return }
                image = UIImage(cgImage: frame.image)
            }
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
