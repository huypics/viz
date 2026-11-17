import Foundation
import AVFoundation
import CoreMedia
let a = AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1])); let sem=DispatchSemaphore(value:0)
Task {
 do {
 let track=try await a.loadTracks(withMediaType:.audio)[0]; let reader=try AVAssetReader(asset:a)
 let out=AVAssetReaderTrackOutput(track:track,outputSettings:[AVFormatIDKey:kAudioFormatLinearPCM,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false,AVLinearPCMIsBigEndianKey:false]); reader.add(out); reader.startReading()
 var bins=[Int](repeating:0,count:20), totals=[Int](repeating:0,count:20)
 while let sample=out.copyNextSampleBuffer() {
  guard let block=CMSampleBufferGetDataBuffer(sample) else { continue }; let t=CMSampleBufferGetPresentationTimeStamp(sample).seconds
  let length=CMBlockBufferGetDataLength(block); var bytes=[UInt8](repeating:0,count:length); CMBlockBufferCopyDataBytes(block,atOffset:0,dataLength:length,destination:&bytes)
  for i in stride(from:0,to:length-1,by:2) { let time=t+Double(i/2)/48000; let k=Int(time*10); if k>=0 && k<20 { let val=Int16(bitPattern: UInt16(bytes[i]) | UInt16(bytes[i+1]) << 8); totals[k]+=1; if abs(Int(val))>500 { bins[k]+=1 } } }
 }
 print("audio bins=\(bins) totals=\(totals)")
 guard bins[1] == 0 && bins[3] == 0 && bins[6] > 500 && bins[12] > 500 && bins[17] == 0 && bins[19] == 0 else { fatalError("audio windows") }
 } catch {print("FAIL \(error)");exit(1)};sem.signal()
};sem.wait()
