import AVFoundation
import WhisperKit

struct CaptionCue: Identifiable, Sendable {
    var id = UUID()
    var start: Double
    var end: Double
    var text: String
}

struct CaptionTranscript: Sendable {
    var cues: [CaptionCue]
    var sourceLanguage: String
}

/// Offline multilingual transcription. The video is reduced to an audio-only
/// M4A first so recognition never needs to decode its high-resolution frames.
enum CaptionTranscription {
    static func generate(asset: AVAsset, progress: @escaping @Sendable (Double) -> Void) async throws -> CaptionTranscript {
        let audioURL = FileManager.default.temporaryDirectory.appendingPathComponent("viz-caption-\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard !audioTracks.isEmpty else { throw CaptionError.noAudio }
        guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw CaptionError.audioPreparation
        }
        exporter.outputURL = audioURL
        exporter.outputFileType = .m4a
        try await exporter.export(to: audioURL, as: .m4a)
        progress(0.12)
        let whisper = try await WhisperKit()
        progress(0.25)
        let decode = DecodingOptions(language: nil, usePrefillPrompt: false, detectLanguage: true,
                                     wordTimestamps: true, chunkingStrategy: .vad)
        let input = AudioInputOptions(audioLoadingMode: .incremental)
        let results = try await whisper.transcribe(audioPath: audioURL.path, audioInputOptions: input,
                                                    decodeOptions: decode) { _ in true }
        let segments = results.flatMap(\.segments)
        let cues = segments.compactMap { segment -> CaptionCue? in
            let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, segment.start.isFinite, segment.end.isFinite, segment.end > segment.start else { return nil }
            return CaptionCue(start: Double(segment.start), end: Double(segment.end), text: text)
        }
        guard !cues.isEmpty else { throw CaptionError.noSpeech }
        progress(1)
        return CaptionTranscript(cues: cues, sourceLanguage: results.first?.language ?? "und")
    }
}

enum CaptionError: LocalizedError {
    case noAudio, audioPreparation, noSpeech
    var errorDescription: String? {
        switch self {
        case .noAudio: "This video has no audio track to caption."
        case .audioPreparation: "Could not prepare the video audio for captions."
        case .noSpeech: "No speech was detected in this video."
        }
    }
}
