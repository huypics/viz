import Foundation
import AVFoundation
import CoreVideo
// Synthetic asymmetric gradient; the mode controls track metadata, not pixels.
guard CommandLine.arguments.count == 3 else { fatalError("usage: GenerateOrientationFixture <output.mp4> <right|left|down|mirror|rightMirror>") }
let url = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.removeItem(at: url)
let w = try AVAssetWriter(outputURL: url, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 180])
let a = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,kCVPixelBufferWidthKey as String:320,kCVPixelBufferHeightKey as String:180])
switch CommandLine.arguments[2] {
case "right": input.transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 180, ty: 0)
case "left": input.transform = CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: 320)
case "down": input.transform = CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: 320, ty: 180)
case "rightMirror": input.transform = CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)
case "mirror": input.transform = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 320, ty: 0)
default: fatalError("unknown orientation")
}
w.add(input); w.startWriting(); w.startSession(atSourceTime: .zero)
for i in 0..<90 {
 while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
 var b: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, a.pixelBufferPool!, &b)
 CVPixelBufferLockBaseAddress(b!, []); let base = CVPixelBufferGetBaseAddress(b!)!.assumingMemoryBound(to: UInt8.self); let stride = CVPixelBufferGetBytesPerRow(b!)
 for y in 0..<180 { for x in 0..<320 { let p = base + y * stride + x * 4; p[0] = UInt8(i * 2); p[1] = UInt8(x * 255 / 320); p[2] = UInt8(y * 255 / 180); p[3] = 255 } }
 CVPixelBufferUnlockBaseAddress(b!, []); a.append(b!, withPresentationTime: CMTime(value: Int64(i), timescale: 30))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); w.finishWriting { sem.signal() }; sem.wait(); print(w.status.rawValue)
