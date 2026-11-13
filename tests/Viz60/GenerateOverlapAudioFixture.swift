import AVFoundation
import Foundation

/// Six seconds of synthetic mono PCM with short 2 kHz markers at 0.5 and 4.0 s.
@main struct GenerateOverlapAudioFixture {
    static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1])
        guard !FileManager.default.fileExists(atPath: output.path) else { fatalError("Output already exists") }
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 288000)!
        buffer.frameLength = buffer.frameCapacity
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(buffer.frameLength) {
            let marker = min(abs(i - 24000), abs(i - 192000)) < 240
            samples[i] = marker ? Float(0.3 * sin(Double(i) * 2 * .pi * 2000 / 48000)) : 0
        }
        let file = try AVAudioFile(forWriting: output, settings: format.settings)
        try file.write(from: buffer)
        print("PASS synthetic overlap/photo-transition audio fixture")
    }
}
