import Foundation
import AVFoundation
import CoreMedia

@main struct AudioMixPersistenceIntegration {
    static func main() throws {
        let zero = ProjectTime(.zero)
        let original = ProjectAudio(id: UUID(), filename: "audio.wav", sourceStart: zero, duration: ProjectTime(CMTime(seconds: 2, preferredTimescale: 600)), timelineStart: zero)
        let oldData = try JSONEncoder().encode(original)
        let oldDecoded = try JSONDecoder().decode(ProjectAudio.self, from: oldData)
        guard oldDecoded.mix == nil else { fatalError("Legacy audio should remain unmodified") }
        var edited = oldDecoded
        edited.mix = AudioClipMix(volume: 0.4, muted: true, fadeIn: 0.25, fadeOut: 0.5)
        let saved = try JSONEncoder().encode(edited)
        let reopened = try JSONDecoder().decode(ProjectAudio.self, from: saved)
        guard reopened == edited else { fatalError("Audio mix was not preserved") }
        let oldClip = ProjectClip(id: UUID(), filename: "video.mp4", start: zero,
                                  duration: ProjectTime(CMTime(seconds: 2, preferredTimescale: 600)))
        let decodedClip = try JSONDecoder().decode(ProjectClip.self, from: JSONEncoder().encode(oldClip))
        guard decodedClip.sourceAudioMix == nil else { fatalError("Legacy clip should retain default source audio") }
        var editedClip = decodedClip
        editedClip.sourceAudioMix = AudioClipMix(volume: 0.3, muted: false, fadeIn: 0.2, fadeOut: 0.4)
        let reopenedClip = try JSONDecoder().decode(ProjectClip.self, from: JSONEncoder().encode(editedClip))
        guard reopenedClip == editedClip else { fatalError("Source audio mix was not preserved") }
        print("PASS legacy decoding and independent/source audio mix round-trips")
    }
}
