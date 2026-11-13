import AVFoundation
import AudioToolbox
import Foundation

/// The synthetic independent tone occupies [2.5, 5.125) seconds before the
/// next source-audio clip begins. Threshold allowance: 40 ms for AAC edges.
@main struct VerifyMixedJourneyAudio {
    static func main() async throws {
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        guard !tracks.isEmpty else { fatalError("No audio output") }
        var active: [Double] = [], before = 0, gap = 0, sourceB = 0, sourceC = 0
        for track in tracks {
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
                AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1
            ])
            guard reader.canAdd(output) else { fatalError("Cannot read audio") }
            reader.add(output); guard reader.startReading() else { throw reader.error! }
            while let sample = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
                let count = CMBlockBufferGetDataLength(block), start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
                var bytes = [UInt8](repeating: 0, count: count)
                guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("PCM read") }
                for index in stride(from: 0, to: max(0, count - 1), by: 2) {
                    let value = Int16(bitPattern: UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8)
                    guard abs(Int(value)) > 1000 else { continue }
                    let time = start + Double(index / 2) / 48000
                    if time >= 2.4 && time < 5.225 { active.append(time) }
                    if time < 2.4 { before += 1 }
                    if time >= 5.225 && time < 6.0 { gap += 1 }
                    if time >= 6.4 && time < 8.5 { sourceB += 1 }
                    if time >= 9.0 && time < 11.5 { sourceC += 1 }
                }
            }
            guard reader.status == .completed else { throw reader.error! }
        }
        guard let first = active.min(), let last = active.max(), active.count > 100,
              abs(first - 2.5) <= 0.04, abs(last - 5.125) <= 0.04, before == 0, gap == 0,
              sourceB > 100, sourceC > 100 else { fatalError("Audio timing mismatch") }
        print("PASS mixed journey independent tone onset=\(first) end=\(last) onsetOffsetMs=\((first - 2.5) * 1000) endOffsetMs=\((last - 5.125) * 1000) sourceBActive=\(sourceB) sourceCActive=\(sourceC)")
    }
}
