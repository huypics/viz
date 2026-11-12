import Foundation
import AVFoundation
import CoreVideo
let url = URL(fileURLWithPath: "/tmp/viz60-hlg-tagged.mp4")
try? FileManager.default.removeItem(at: url)
let w = try AVAssetWriter(outputURL: url, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 180, AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_2020, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_2100_HLG, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_2020]])
let a = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,kCVPixelBufferWidthKey as String:320,kCVPixelBufferHeightKey as String:180])
w.add(input); w.startWriting(); w.startSession(atSourceTime: .zero)
for i in 0..<90 {
 while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
 var b: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, a.pixelBufferPool!, &b)
 CVPixelBufferLockBaseAddress(b!, []); let base = CVPixelBufferGetBaseAddress(b!)!.assumingMemoryBound(to: UInt8.self); let stride = CVPixelBufferGetBytesPerRow(b!)
 for y in 0..<180 { for x in 0..<320 { let p = base + y * stride + x * 4; p[0] = UInt8(i * 2); p[1] = UInt8(x * 255 / 320); p[2] = UInt8(y * 255 / 180); p[3] = 255 } }
 CVPixelBufferUnlockBaseAddress(b!, []); a.append(b!, withPresentationTime: CMTime(value: Int64(i), timescale: 30))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); w.finishWriting { sem.signal() }; sem.wait(); print(w.status.rawValue)
