import Foundation
import AVFoundation
import CoreMedia

let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let expectedStart = Double(CommandLine.arguments[2])!
let expectedEnd = Double(CommandLine.arguments[3])!
let done = DispatchSemaphore(value: 0)
Task {
    do {
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else { fatalError("Missing audio") }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVNumberOfChannelsKey: 1, AVSampleRateKey: 48000])
        guard reader.canAdd(output) else { fatalError("Cannot add PCM output") }
        reader.add(output); guard reader.startReading() else { fatalError("Reader failed") }
        var first: Double?, last: Double?
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            let count = CMBlockBufferGetDataLength(block); var bytes = [UInt8](repeating: 0, count: count)
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count, destination: &bytes)
            for i in stride(from: 0, to: count - 1, by: 2) {
                let value = Int16(bitPattern: UInt16(bytes[i]) | UInt16(bytes[i + 1]) << 8)
                if abs(Int(value)) > 500 {
                    let t = time + Double(i / 2) / 48000
                    if first == nil { first = t }; last = t
                }
            }
        }
        guard reader.status == .completed, let first, let last else { fatalError("No decoded signal") }
        print("expectedStart=\(expectedStart) observedFirst=\(first) offsetMs=\((first-expectedStart)*1000) expectedEnd=\(expectedEnd) observedLast=\(last) offsetMs=\((last-expectedEnd)*1000)")
        guard abs(first - expectedStart) < 0.08, abs(last - expectedEnd) < 0.08 else { fatalError("Audio timing outside 80 ms tolerance") }
    } catch { print("FAIL \(error)"); exit(1) }
    done.signal()
}
done.wait()
