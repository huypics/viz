import Foundation
import AVFoundation

struct CC0Sound: Decodable, Identifiable, Sendable {
    let id: String
    let title: String
    let creator: String?
    let url: URL
    let landingURL: URL
    let license: String
    let licenseURL: URL
    let filetype: String
    let duration: Int?

    enum CodingKeys: String, CodingKey {
        case id, title, creator, url, license, filetype, duration
        case landingURL = "foreign_landing_url"
        case licenseURL = "license_url"
    }

    var isUsable: Bool {
        UUID(uuidString: id) != nil && license.lowercased() == "cc0"
            && licenseURL.host == "creativecommons.org"
            && licenseURL.path.hasPrefix("/publicdomain/zero/")
            && url.scheme == "https" && url.host == "cdn.freesound.org"
            && landingURL.scheme == "https" && landingURL.host == "freesound.org"
            && ["mp3", "wav", "m4a", "aac", "flac"].contains(filetype.lowercased())
    }

    var attribution: SoundAttribution {
        SoundAttribution(title: title, creator: creator ?? "", sourceURL: landingURL.absoluteString,
                         license: "CC0-1.0", licenseURL: licenseURL.absoluteString, provider: "Openverse / Freesound")
    }
}

actor OpenverseAudioLibrary {
    static let shared = OpenverseAudioLibrary()
    struct Page: Decodable, Sendable {
        let results: [CC0Sound]
        let page: Int
        let pageCount: Int
        enum CodingKeys: String, CodingKey { case results, page; case pageCount = "page_count" }
    }
    enum LibraryError: LocalizedError {
        case unavailable, rateLimited, invalidAudio, tooLarge
        var errorDescription: String? {
            switch self {
            case .unavailable: "Online sounds are unavailable. You can still use the on-device library."
            case .rateLimited: "The online search limit was reached. Please try again later."
            case .invalidAudio: "This recording is unavailable or cannot be played."
            case .tooLarge: "This recording is too large. Choose a shorter sound."
            }
        }
    }
    private let session: URLSession
    private var pages: [String: (Date, Page)] = [:]
    private let cache: URL
    private let byteLimit = 80 * 1024 * 1024

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpAdditionalHeaders = ["User-Agent": "Viz/6.0 (CC0 audio search)"]
        configuration.timeoutIntervalForRequest = 25
        session = URLSession(configuration: configuration)
        cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VizCC0Audio", isDirectory: true)
    }

    func search(_ query: String, page: Int = 1) async throws -> Page {
        let key = "\(query)|\(page)"
        if let hit = pages[key], Date().timeIntervalSince(hit.0) < 300 { return hit.1 }
        var components = URLComponents(string: "https://api.openverse.org/v1/audio/")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query), URLQueryItem(name: "license", value: "cc0"),
            URLQueryItem(name: "source", value: "freesound"), URLQueryItem(name: "page_size", value: "20"),
            URLQueryItem(name: "page", value: String(page))
        ]
        let (data, response) = try await session.data(from: components.url!)
        try Task.checkCancellation()
        try validate(response)
        let result = try JSONDecoder().decode(Page.self, from: data)
        let accepted = Page(results: result.results.filter(\.isUsable), page: result.page, pageCount: result.pageCount)
        if pages.count >= 64 { pages.removeAll() }
        pages[key] = (Date(), accepted)
        return accepted
    }

    func audioURL(for sound: CC0Sound) async throws -> URL {
        guard sound.isUsable else { throw LibraryError.invalidAudio }
        let fm = FileManager.default
        try fm.createDirectory(at: cache, withIntermediateDirectories: true)
        let destination = cache.appendingPathComponent(sound.id).appendingPathExtension(sound.filetype.lowercased())
        if fm.fileExists(atPath: destination.path) {
            try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: destination.path)
            return destination
        }
        let (temporary, response) = try await session.download(from: sound.url)
        defer { try? fm.removeItem(at: temporary) }
        try Task.checkCancellation()
        try validate(response)
        let size = try temporary.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size > 0 else { throw LibraryError.invalidAudio }
        guard size <= 30 * 1024 * 1024 else { throw LibraryError.tooLarge }
        trimCache(incoming: size)
        // The suffix tells AVFoundation the container type; validate before publishing the cache entry.
        let staged = cache.appendingPathComponent(UUID().uuidString).appendingPathExtension(sound.filetype.lowercased())
        try fm.moveItem(at: temporary, to: staged)
        defer { try? fm.removeItem(at: staged) }
        let asset = AVURLAsset(url: staged)
        let duration = try await asset.load(.duration)
        guard duration.isNumeric, duration.seconds > 0,
              !(try await asset.loadTracks(withMediaType: .audio)).isEmpty else { throw LibraryError.invalidAudio }
        try Task.checkCancellation()
        if !fm.fileExists(atPath: destination.path) { try fm.moveItem(at: staged, to: destination) }
        return destination
    }

    private func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, http.url?.scheme == "https" else { throw LibraryError.unavailable }
        if http.statusCode == 429 { throw LibraryError.rateLimited }
        guard (200..<300).contains(http.statusCode) else { throw LibraryError.unavailable }
    }

    private func trimCache(incoming: Int) {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(at: cache, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])) ?? []
        let entries = files.compactMap { url -> (URL, Int, Date)? in
            guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) else { return nil }
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
        }.sorted { $0.2 < $1.2 }
        var total = entries.reduce(incoming) { $0 + $1.1 }
        for entry in entries where total > byteLimit {
            if (try? fm.removeItem(at: entry.0)) != nil { total -= entry.1 }
        }
    }
}
