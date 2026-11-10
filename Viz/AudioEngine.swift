import AVFoundation

/// Builds one timeline for both playback and export. Times are in original-source seconds.
@MainActor enum AudioEngine {
    static func build(project: VideoProject) async throws -> (AVMutableComposition, AVAudioMix) {
        let composition = AVMutableComposition()
        let source = AVURLAsset(url: ProjectStore.mediaURL(for: project))
        let fullRange = CMTimeRange(start: .zero, duration: CMTime(seconds: project.sourceDuration, preferredTimescale: 600))
        guard let video = try await source.loadTracks(withMediaType: .video).first,
              let destinationVideo = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw AudioEngineError.missingVideo
        }
        try destinationVideo.insertTimeRange(fullRange, of: video, at: .zero)
        destinationVideo.preferredTransform = try await video.load(.preferredTransform)

        var tracks: [(AVCompositionTrack, AudioLayer?)] = []
        for original in try await source.loadTracks(withMediaType: .audio) {
            guard let destination = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { continue }
            try destination.insertTimeRange(fullRange, of: original, at: .zero)
            tracks.append((destination, nil))
        }

        for layer in project.audioLayers where !layer.muted && layer.duration > 0.01 {
            let url = ProjectStore.audioURL(for: project, filename: layer.filename)
            guard FileManager.default.fileExists(atPath: url.path) else { throw AudioEngineError.missingAudio(layer.name) }
            let asset = AVURLAsset(url: url)
            guard let sourceTrack = try await asset.loadTracks(withMediaType: .audio).first else { throw AudioEngineError.missingAudio(layer.name) }
            let sourceDuration = try await asset.load(.duration).seconds
            guard sourceDuration.isFinite && sourceDuration > layer.sourceOffset + 0.01 else { throw AudioEngineError.missingAudio(layer.name) }
            guard let destination = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { continue }
            var remaining = min(layer.duration, project.sourceDuration - layer.start)
            var cursor = layer.start
            var offset = layer.sourceOffset
            while remaining > 0.01 {
                let segment = min(remaining, sourceDuration - offset)
                let range = CMTimeRange(start: CMTime(seconds: offset, preferredTimescale: 600),
                                        duration: CMTime(seconds: segment, preferredTimescale: 600))
                try destination.insertTimeRange(range, of: sourceTrack, at: CMTime(seconds: cursor, preferredTimescale: 600))
                remaining -= segment; cursor += segment; offset = 0
                if !layer.loop { break }
            }
            tracks.append((destination, layer))
        }

        let speed = max(0.1, project.speed)
        if speed != 1 {
            composition.scaleTimeRange(fullRange, toDuration: CMTime(seconds: project.sourceDuration / speed, preferredTimescale: 600))
        }
        // Each source has its own gain. Reserve headroom for the worst overlap.
        let sum = tracks.reduce(0.0) { total, entry in
            total + (entry.1?.muted == true ? 0 : (entry.1?.volume ?? (project.sourceMuted ? 0 : project.sourceVolume)))
        }
        let headroom = min(1, 0.9 / max(0.9, sum))
        let mix = AVMutableAudioMix()
        mix.inputParameters = tracks.map { track, layer in
            let parameters = AVMutableAudioMixInputParameters(track: track)
            parameters.audioTimePitchAlgorithm = .spectral
            let start = (layer?.start ?? project.trimStart) / speed
            let end = min(project.sourceDuration, (layer?.start ?? project.trimStart) + (layer?.duration ?? project.duration)) / speed
            let desiredVolume = layer?.volume ?? project.sourceVolume
            let gain = Float(headroom * ((layer?.muted ?? project.sourceMuted) ? 0 : desiredVolume))
            let fadeIn = min((layer?.fadeIn ?? project.sourceFadeIn) / speed, max(0, end - start) / 2)
            let fadeOut = min((layer?.fadeOut ?? project.sourceFadeOut) / speed, max(0, end - start) / 2)
            parameters.setVolume(gain, at: CMTime(seconds: start, preferredTimescale: 600))
            if fadeIn > 0 {
                parameters.setVolumeRamp(fromStartVolume: 0, toEndVolume: gain,
                                         timeRange: CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600), duration: CMTime(seconds: fadeIn, preferredTimescale: 600)))
            }
            if fadeOut > 0 {
                parameters.setVolumeRamp(fromStartVolume: gain, toEndVolume: 0,
                                         timeRange: CMTimeRange(start: CMTime(seconds: end - fadeOut, preferredTimescale: 600), duration: CMTime(seconds: fadeOut, preferredTimescale: 600)))
            }
            return parameters
        }
        return (composition, mix)
    }
}

enum AudioEngineError: LocalizedError {
    case missingVideo, missingAudio(String)
    var errorDescription: String? {
        switch self {
        case .missingVideo: "The source video is unavailable."
        case .missingAudio(let name): "The audio for \(name) is missing."
        }
    }
}
