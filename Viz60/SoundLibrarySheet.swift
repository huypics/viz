import SwiftUI
import AVFoundation

private struct BundledSound: Decodable, Identifiable {
    let id: String
    let title: String
    let category: String
    let artist: String
    let filename: String
    let tags: String
    let source: String
    let license: String

    var url: URL? {
        Bundle.main.url(forResource: filename, withExtension: nil, subdirectory: "SoundLibrary")
            ?? Bundle.main.url(forResource: filename, withExtension: nil)
    }
    var attribution: SoundAttribution? {
        guard license == "CC0-1.0" else { return nil }
        return SoundAttribution(title: title, creator: artist, sourceURL: source, license: license,
                                licenseURL: "https://creativecommons.org/publicdomain/zero/1.0/", provider: "OpenGameArt")
    }
    static func load() -> [BundledSound] {
        let url = Bundle.main.url(forResource: "catalog", withExtension: "json", subdirectory: "SoundLibrary")
            ?? Bundle.main.url(forResource: "catalog", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url),
              let sounds = try? JSONDecoder().decode([BundledSound].self, from: data) else { return [] }
        return sounds.filter { $0.url != nil }
    }
}

@MainActor private final class SoundPreviewPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var playing: String?
    private var player: AVAudioPlayer?

    func play(url: URL, id: String) throws {
        stop()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback)
        try session.setActive(true)
        let next = try AVAudioPlayer(contentsOf: url)
        next.delegate = self
        guard next.prepareToPlay(), next.play() else { throw OpenverseAudioLibrary.LibraryError.invalidAudio }
        player = next; playing = id
    }
    func stop() { player?.stop(); player = nil; playing = nil }
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playing = nil }
    }
}

@MainActor private final class CC0Search: ObservableObject {
    @Published var results: [CC0Sound] = []
    @Published var loading = false
    @Published var error: String?
    @Published var hasMore = false
    private var query = ""
    private var page = 0
    private var generation = 0

    func start(query: String) async {
        generation += 1
        let token = generation
        self.query = query; page = 0; results = []; error = nil; hasMore = false; loading = true
        do {
            try await Task.sleep(for: .milliseconds(450))
            let batch = try await OpenverseAudioLibrary.shared.search(query)
            try Task.checkCancellation()
            guard generation == token else { return }
            results = batch.results; page = batch.page; hasMore = batch.page < batch.pageCount
        } catch {
            if generation == token, !Task.isCancelled { self.error = error.localizedDescription }
        }
        if generation == token { loading = false }
    }
    func more() async {
        guard !loading, hasMore else { return }
        let token = generation; loading = true; error = nil
        do {
            let batch = try await OpenverseAudioLibrary.shared.search(query, page: page + 1)
            try Task.checkCancellation()
            guard generation == token else { return }
            let existing = Set(results.map(\.id))
            results += batch.results.filter { !existing.contains($0.id) }
            page = batch.page; hasMore = batch.page < batch.pageCount
        } catch {
            if generation == token, !Task.isCancelled { self.error = error.localizedDescription }
        }
        if generation == token { loading = false }
    }
}

struct SoundLibrarySheet: View {
    let add: (URL, SoundAttribution?) async -> Bool
    @Environment(\.dismiss) private var dismiss
    @StateObject private var preview = SoundPreviewPlayer()
    @StateObject private var online = CC0Search()
    @State private var search = ""
    @State private var category = "Music"
    @State private var busyID: String?
    @State private var error: String?
    @State private var transfer: Task<Void, Never>?
    private let sounds = BundledSound.load()

    private var results: [BundledSound] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return sounds.filter {
            $0.category == category && (query.isEmpty || "\($0.title) \($0.artist) \($0.tags)".localizedCaseInsensitiveContains(query))
        }
    }
    private var onlineQuery: String {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return category == "Music" ? "music" : "sound" }
        return query
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Library", selection: $category) {
                    Text("Music").tag("Music")
                    Text("Sounds").tag("Sounds")
                }.pickerStyle(.segmented).padding(.horizontal, 20).padding(.bottom, 8)
                List {
                    if !online.results.isEmpty {
                        Section("Online · CC0") {
                            ForEach(online.results) { sound in
                                soundRow(id: sound.id, title: sound.title, artist: sound.creator,
                                         attribution: sound.attribution) {
                                    try await OpenverseAudioLibrary.shared.audioURL(for: sound)
                                }
                            }
                        }
                    }
                    if online.loading {
                        HStack { Spacer(); ProgressView(); Spacer() }.listRowBackground(Color.clear)
                    } else if online.hasMore {
                        Button("Load more") { Task { await online.more() } }
                            .frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("sound.online.more")
                    }
                    if let message = online.error {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(message).font(.caption).foregroundStyle(.secondary)
                            Button("Retry") { Task { await online.start(query: onlineQuery) } }
                        }.listRowBackground(Color.clear)
                    }
                    if !results.isEmpty {
                        Section("On device") {
                            ForEach(results) { sound in
                                soundRow(id: sound.id, title: sound.title, artist: nil, attribution: sound.attribution) {
                                    guard let url = sound.url else { throw CocoaError(.fileNoSuchFile) }
                                    return url
                                }
                            }
                        }
                    }
                    if !online.loading, online.error == nil, online.results.isEmpty, results.isEmpty {
                        Text("No results").font(.subheadline).foregroundStyle(.secondary).listRowBackground(Color.clear)
                    }
                }.listStyle(.plain)
                VStack(spacing: 2) {
                    Link("Audio search by Openverse · CC0", destination: URL(string: "https://openverse.org/about")!)
                    Text("Not endorsed or certified by Openverse.").foregroundStyle(.secondary)
                }.font(.system(size: 10)).padding(.vertical, 6)
            }
            .searchable(text: $search, prompt: "Search sounds")
            .navigationTitle("Sound").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close sound library")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Link("Openverse · CC0 sources", destination: URL(string: "https://openverse.org/audio/?license=cc0")!)
                        Link("Music by TAD · CC0", destination: URL(string: "https://opengameart.org/content/lofi-compilation")!)
                    } label: { Image(systemName: "info.circle") }.accessibilityLabel("Sound credits")
                }
            }
            .alert("Sound unavailable", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
            .background(VizWorkspaceStyle.background)
        }
        .task(id: onlineQuery) { await online.start(query: onlineQuery) }
        .tint(VizWorkspaceStyle.accent)
        .onChange(of: category) { _, _ in transfer?.cancel(); busyID = nil; preview.stop() }
        .onDisappear { transfer?.cancel(); preview.stop() }
    }

    private func soundRow(id: String, title: String, artist: String?, attribution: SoundAttribution?,
                          resolve: @escaping () async throws -> URL) -> some View {
        HStack(spacing: 10) {
            Button {
                if preview.playing == id { preview.stop() }
                else { perform(id: id, adding: false, attribution: attribution, resolve: resolve) }
            } label: {
                if busyID == id { ProgressView().frame(width: 44, height: 44) }
                else { Image(systemName: preview.playing == id ? "stop.fill" : "play.fill").font(.system(size: 16)).frame(width: 44, height: 44) }
            }
            .buttonStyle(.plain).disabled(busyID != nil)
            .accessibilityLabel("\(preview.playing == id ? "Stop" : "Preview") \(title)").accessibilityIdentifier("sound.preview.\(id)")
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline).lineLimit(2)
                if let artist, !artist.isEmpty { Text(artist).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 0)
            Button { perform(id: id, adding: true, attribution: attribution, resolve: resolve) } label: {
                Image(systemName: "plus").frame(width: 44, height: 44)
            }
            .buttonStyle(.plain).disabled(busyID != nil)
            .accessibilityLabel("Add \(title)").accessibilityIdentifier("sound.add.\(id)")
        }
        .contextMenu {
            if let attribution, let url = URL(string: attribution.sourceURL), url.scheme == "https" {
                Link("Source · CC0", destination: url)
            }
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
        .listRowBackground(Color.clear)
    }

    private func perform(id: String, adding: Bool, attribution: SoundAttribution?,
                         resolve: @escaping () async throws -> URL) {
        guard busyID == nil else { return }
        transfer?.cancel(); preview.stop(); busyID = id
        transfer = Task {
            defer { if busyID == id { busyID = nil } }
            do {
                let url = try await resolve()
                try Task.checkCancellation()
                if adding {
                    if await add(url, attribution) { dismiss() }
                    else { error = "This sound could not be added." }
                } else { try preview.play(url: url, id: id) }
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
