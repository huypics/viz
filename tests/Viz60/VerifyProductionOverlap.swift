import AVFoundation
import AudioToolbox
import CoreMedia
import CoreVideo
import Foundation

/// Inspect the UI-produced filtered video/photo export with known overlapping markers.
@main struct VerifyProductionOverlap {
    static func main() async throws {
        setbuf(stdout, nil)
        let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        let videoTrack = try await asset.loadTracks(withMediaType: .video)[0]
        let videoReader = try AVAssetReader(asset: asset)
        let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        videoReader.add(videoOutput); guard videoReader.startReading() else { throw videoReader.error! }
        var flashes: [Double] = []
        while let sample = videoOutput.copyNextSampleBuffer(), let pixel = CMSampleBufferGetImageBuffer(sample) {
            CVPixelBufferLockBaseAddress(pixel, .readOnly)
            let bytes = CVPixelBufferGetBaseAddress(pixel)!.assumingMemoryBound(to: UInt8.self)
            let value = bytes[(CVPixelBufferGetHeight(pixel)/2)*CVPixelBufferGetBytesPerRow(pixel)+(CVPixelBufferGetWidth(pixel)/2)*4]
            CVPixelBufferUnlockBaseAddress(pixel, .readOnly)
            if value > 180 { flashes.append(CMSampleBufferGetPresentationTimeStamp(sample).seconds) }
        }
        guard videoReader.status == .completed, let flash = flashes.min(by: { abs($0 - 1.0) < abs($1 - 0.5) }), abs(flash - 1.0) <= 1.0/30.0 else { fatalError("Missing video marker") }
        print("video_flash=\(flash)")
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        print("audio_tracks=\(tracks.count)")
        if let group = try await asset.loadMediaSelectionGroup(for: .audible) { print("audible_alternatives=\(group.options.count)") }
        else { print("audible_alternatives=none") }
        var contains1k = false, contains2k = false, sameTrack = false
        for track in tracks {
            let reader = try AVAssetReader(asset: asset)
            let pcm = AVAssetReaderTrackOutput(track: track, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1])
            reader.add(pcm); guard reader.startReading() else { throw reader.error! }
            var re1 = 0.0, im1 = 0.0, re2 = 0.0, im2 = 0.0, count = 0, onset = Double.infinity
            var totalSamples = 0, clippedSamples = 0
            var photoRe = 0.0, photoIm = 0.0, photoCount = 0, photoOnset = Double.infinity
            while let sample = pcm.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(sample) {
                let start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
                let n = CMBlockBufferGetDataLength(block); var bytes = [UInt8](repeating: 0, count: n)
                guard CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: n, destination: &bytes) == kCMBlockBufferNoErr else { fatalError("PCM read") }
                for i in stride(from: 0, to: max(0,n-1), by: 2) {
                    let time = start + Double(i/2)/48000
                    let value = Double(Int16(bitPattern: UInt16(bytes[i]) | (UInt16(bytes[i+1]) << 8))) / 32768
                    totalSamples += 1; if abs(value) >= 0.999 { clippedSamples += 1 }
                    if time >= 4.485 && time < 4.515 {
                        if abs(value) > 0.03 { photoOnset = min(photoOnset, time) }
                        let phase = 2 * Double.pi * 2000 * time
                        photoRe += value * cos(phase); photoIm += value * sin(phase); photoCount += 1
                    }
                    guard time >= 0.985 && time < 1.015 else { continue }
                    if abs(value) > 0.03 { onset = min(onset,time) }
                    let phase1 = 2 * Double.pi * 1000 * time, phase2 = 2 * Double.pi * 2000 * time
                    re1 += value * cos(phase1); im1 += value * sin(phase1)
                    re2 += value * cos(phase2); im2 += value * sin(phase2); count += 1
                }
            }
            guard reader.status == .completed && count > 0 else { fatalError("No decoded audio") }
            let a1 = 2 * hypot(re1,im1) / Double(count), a2 = 2 * hypot(re2,im2) / Double(count)
            print("clipped=\(clippedSamples)/\(totalSamples)")
            guard clippedSamples == 0 else { fatalError("Clipped fixture audio") }
            let photoAmplitude = photoCount > 0 ? 2 * hypot(photoRe, photoIm) / Double(photoCount) : 0
            print("photo_marker_2k=\(photoAmplitude) onset_offset_ms=\((photoOnset - 4.5) * 1000)")
            guard photoAmplitude > 0.02, photoOnset.isFinite, abs(photoOnset - 4.5) <= 1.0/30.0 else { fatalError("Missing or mistimed photo-interval audio marker") }
            let has1 = a1 > 0.02, has2 = a2 > 0.02
            contains1k = contains1k || has1; contains2k = contains2k || has2; sameTrack = sameTrack || (has1 && has2)
            print("track=\(track.trackID) 1k=\(a1) 2k=\(a2) onset_minus_flash_ms=\((onset - flash)*1000)")
            if has1 || has2 { guard onset.isFinite && abs(onset - flash) <= 1.0 / 30.0 else { fatalError("Marker onset outside tolerance") } }
        }
        guard contains1k && contains2k else { fatalError("Missing an encoded source marker") }
        guard sameTrack && tracks.count == 1 else { fatalError("Overlapping markers were not exported as one mixed audio track") }
        print("PASS both markers present in one decoded track; playback still not verified")
    }
}
