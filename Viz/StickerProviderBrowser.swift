import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Browser results are display-only. Provider media is never stored in a project or exported.
private enum StickerProvider: String, CaseIterable {
    case iconScout = "IconScout"
    case klipy = "KLIPY"

    var configured: Bool {
        switch self {
        case .iconScout:
            return (Bundle.main.object(forInfoDictionaryKey: "ICONSCOUT_SEARCH_ENABLED") as? String) == "YES"
        case .klipy:
            guard let key = Bundle.main.object(forInfoDictionaryKey: "KLIPY_APP_KEY") as? String else { return false }
            return !key.isEmpty && !key.contains("$(")
        }
    }
}

private struct ProviderSticker: Identifiable {
    let id: String
    let title: String
    let creator: String?
    let previewURL: URL
    let pageURL: URL?
}

private enum ProviderError: LocalizedError {
    case unavailable, accessDenied, rateLimited, invalidResponse, server(Int)
    var errorDescription: String? {
        switch self {
        case .unavailable: "This provider is not configured or the network is unavailable."
        case .accessDenied: "Provider access is not enabled for this app."
        case .rateLimited: "Too many requests. Try again later."
        case .invalidResponse: "This provider returned an unreadable response."
        case .server(let status): "Provider error (\(status))."
        }
    }
}

/// Uses only public search credentials. Requests and thumbnails use ephemeral sessions with no disk cache.
private enum StickerProviderClient {
    static func search(provider: StickerProvider, query: String, kind: String, page: Int) async throws -> [ProviderSticker] {
        guard provider.configured else { throw ProviderError.unavailable }
        var request: URLRequest
        switch provider {
        case .iconScout:
            var parts = URLComponents(string: "https://api.iconscout.com/v3/search")!
            parts.queryItems = [URLQueryItem(name: "asset", value: "lottie"),
                                URLQueryItem(name: "formats[]", value: "gif"),
                                URLQueryItem(name: "price", value: "free"),
                                URLQueryItem(name: "page", value: String(page)),
                                URLQueryItem(name: "per_page", value: "18")]
            if !query.isEmpty { parts.queryItems?.append(URLQueryItem(name: "query", value: query)) }
            request = URLRequest(url: parts.url!)
            request.setValue("178681278422236", forHTTPHeaderField: "Client-ID")
        case .klipy:
            let key = Bundle.main.object(forInfoDictionaryKey: "KLIPY_APP_KEY") as! String
            guard key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { throw ProviderError.unavailable }
            let path = query.isEmpty ? "trending" : "search"
            var parts = URLComponents(string: "https://api.klipy.com/api/v1/\(key)/\(kind)/\(path)")!
            parts.queryItems = [URLQueryItem(name: "page", value: String(page)),
                                URLQueryItem(name: "per_page", value: "18"),
                                URLQueryItem(name: "content_filter", value: "high")]
            if !query.isEmpty { parts.queryItems?.append(URLQueryItem(name: "q", value: query)) }
            request = URLRequest(url: parts.url!)
        }
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw ProviderError.invalidResponse }
        switch status {
        case 200: break
        case 401, 403: throw ProviderError.accessDenied
        case 429: throw ProviderError.rateLimited
        default: throw ProviderError.server(status)
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data) else { throw ProviderError.invalidResponse }
        let objects = resultArray(raw)
        return objects.compactMap { item in
            guard (item["type"] as? String) != "ad",
                  let preview = mediaURL(item) else { return nil }
            let id = String(describing: item["id"] ?? item["slug"] ?? preview.absoluteString)
            let title = (item["name"] ?? item["title"]) as? String ?? "Animation"
            let creator = (item["author"] ?? item["creator"] ?? item["username"]) as? String
            let page = (item["url"] as? String).flatMap(URL.init(string:))
            return ProviderSticker(id: id, title: title, creator: creator, previewURL: preview, pageURL: page)
        }
    }

    private static func resultArray(_ raw: Any) -> [[String: Any]] {
        if let items = raw as? [[String: Any]] { return items }
        guard let dictionary = raw as? [String: Any] else { return [] }
        for key in ["items", "results", "data"] {
            if let child = dictionary[key] {
                let items = resultArray(child)
                if !items.isEmpty { return items }
            }
        }
        return []
    }

    private static func mediaURL(_ object: [String: Any]) -> URL? {
        for key in ["preview_url", "thumbnail_url", "thumbnail", "preview", "image", "gif", "media", "file", "sm", "xs", "url"] {
            if let value = object[key] as? String,
               let url = URL(string: value), url.scheme == "https", url.host != nil,
               key != "url" || value.contains("static.") { return url }
            if let nested = object[key] as? [String: Any], let url = mediaURL(nested) { return url }
        }
        return nil
    }
}

private struct EphemeralStickerImage: View {
    let url: URL
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { ProgressView().tint(VizColors.textSecondary) }
        }
        .task(id: url) {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.urlCache = nil
            let session = URLSession(configuration: configuration)
            defer { session.invalidateAndCancel() }
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
            request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
            guard let (data, _) = try? await session.data(for: request), data.count < 6_000_000 else { return }
            image = UIImage(data: data)
        }
    }
}

struct StickerProviderBrowser: View {
    @Bindable var model: EditorModel
    @Environment(\.dismiss) private var dismiss
    @State private var provider: StickerProvider = .iconScout
    @State private var kind = "gifs"
    @State private var query = ""
    @State private var page = 1
    @State private var results: [ProviderSticker] = []
    @State private var selected: ProviderSticker?
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var importFiles = false
    @State private var selectedPhoto: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: VizSpacing.s12) {
                HStack(spacing: VizSpacing.s12) {
                    PhotosPicker(selection: $selectedPhoto, matching: .images, preferredItemEncoding: .current) {
                        Label(String(localized: "My GIF from Photos", table: "Viz23"), systemImage: "photo")
                    }
                    Button { importFiles = true } label: { Label(String(localized: "My GIF from Files", table: "Viz23"), systemImage: "folder") }
                }.font(VizTypography.caption).buttonStyle(.bordered).frame(minHeight: 48)
                Picker("Provider", selection: $provider) {
                    ForEach(StickerProvider.allCases, id: \.self) { source in Text(source.rawValue).tag(source) }
                }.pickerStyle(.segmented)
                if provider == .klipy {
                    Picker("Content", selection: $kind) {
                        Text("GIFs").tag("gifs")
                        Text("Stickers").tag("stickers")
                    }.pickerStyle(.segmented)
                }
                HStack(spacing: VizSpacing.s8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(VizColors.textSecondary)
                    TextField(provider == .klipy ? String(localized: "Search KLIPY", table: "Viz23") : String(localized: "Search IconScout", table: "Viz23"), text: $query)
                        .submitLabel(.search).autocorrectionDisabled()
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .frame(width: 44, height: 44).accessibilityLabel(String(localized: "Clear search", table: "Viz23"))
                    }
                }
                .padding(.leading, VizSpacing.s12)
                .frame(minHeight: 48)
                .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                if !provider.configured {
                    ContentUnavailableView(String(localized: "Provider unavailable", table: "Viz23"), systemImage: "wifi.slash",
                                           description: Text(provider == .iconScout ?
                                            String(localized: "IconScout access is not approved for this app. Import your own GIF instead.", table: "Viz23") :
                                            String(localized: "A KLIPY app key is needed. Import your own GIF instead.", table: "Viz23")))
                } else if loading && results.isEmpty {
                    Spacer(); ProgressView(); Spacer()
                } else if let errorMessage {
                    ContentUnavailableView(String(localized: "Could not load animations", table: "Viz23"), systemImage: "exclamationmark.triangle",
                                           description: Text(errorMessage))
                    Button(String(localized: "Retry", table: "Viz23")) { Task { await load(reset: true) } }.frame(minHeight: 44)
                    Spacer()
                } else if results.isEmpty {
                    ContentUnavailableView(String(localized: "No animations found", table: "Viz23"), systemImage: "magnifyingglass",
                                           description: Text("Try another search or import your own GIF.", tableName: "Viz23"))
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: VizSpacing.s12) {
                            ForEach(results) { item in
                                Button { selected = item } label: {
                                    EphemeralStickerImage(url: item.previewURL)
                                        .frame(height: 120).frame(maxWidth: .infinity).clipped()
                                        .background(VizColors.surfaceElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: VizCorners.thumbnail))
                                }.buttonStyle(.plain).accessibilityLabel(item.title)
                            }
                        }
                        Button(String(localized: "More", table: "Viz23")) { Task { await load(reset: false) } }
                            .frame(minHeight: 44).disabled(loading)
                    }
                }
                Text(provider == .klipy ? String(localized: "Powered by KLIPY", table: "Viz23") : "IconScout")
                    .font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
            }
            .padding(VizSpacing.s16)
            .background(VizColors.backgroundPrimary)
            .foregroundStyle(VizColors.textPrimary)
            .navigationTitle("Sticker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .task(id: "\(provider.rawValue):\(kind):\(query)") {
                if !query.isEmpty { try? await Task.sleep(for: .milliseconds(350)) }
                guard !Task.isCancelled else { return }
                await load(reset: true)
            }
            .sheet(item: $selected) { item in
                NavigationStack {
                    VStack(spacing: VizSpacing.s16) {
                        EphemeralStickerImage(url: item.previewURL).frame(height: 240).clipped()
                        Text(item.title).font(VizTypography.sectionHeading)
                        if let creator = item.creator { Text("\(String(localized: "By", table: "Viz23")) \(creator)").font(VizTypography.caption) }
                        Text("Provider animations cannot be added to exported videos until the necessary rights are confirmed.", tableName: "Viz23")
                            .font(VizTypography.body).multilineTextAlignment(.center)
                        if let page = item.pageURL { Link(String(localized: "View on provider", table: "Viz23"), destination: page) }
                    }.padding(VizSpacing.s16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .background(VizColors.backgroundPrimary).foregroundStyle(VizColors.textPrimary)
                        .navigationTitle("Preview").navigationBarTitleDisplayMode(.inline)
                }
            }
            .fileImporter(isPresented: $importFiles, allowedContentTypes: [.gif]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                let data = try? Data(contentsOf: url)
                if scoped { url.stopAccessingSecurityScopedResource() }
                guard let data else { model.errorMessage = AnimatedGIFError.invalid.localizedDescription; return }
                Task {
                    await model.addOwnedGIF(data: data, name: url.deletingPathExtension().lastPathComponent)
                    if model.errorMessage == nil { dismiss() }
                }
            }
            .onChange(of: selectedPhoto) { _, item in
                guard let item else { return }
                Task {
                    do {
                        guard let data = try await item.loadTransferable(type: Data.self) else { throw AnimatedGIFError.invalid }
                        await model.addOwnedGIF(data: data, name: "My GIF")
                        if model.errorMessage == nil { dismiss() }
                    } catch { model.errorMessage = error.localizedDescription }
                    selectedPhoto = nil
                }
            }
        }.preferredColorScheme(.dark)
    }

    private func load(reset: Bool) async {
        guard provider.configured else { results = []; errorMessage = nil; return }
        if reset { results = []; page = 1 }
        loading = true; errorMessage = nil
        do {
            let incoming = try await StickerProviderClient.search(provider: provider, query: query, kind: kind, page: page)
            guard !Task.isCancelled else { return }
            results.append(contentsOf: incoming)
            page += 1
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
        loading = false
    }
}
