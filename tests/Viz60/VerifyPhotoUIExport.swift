import Foundation
import AVFoundation
import CoreGraphics

// Synthetic fixture: photo occupies [3.0, 6.5) after two seeded 3 s videos.
// Preselected thresholds: interior MAE < 8/255; outside MAE > 15/255; duration ±50 ms.
@main struct Inspect {
 static func sample(_ image:CGImage)->[UInt8] { var b=[UInt8](repeating:0,count:64*64*4);let c=CGContext(data:&b,width:64,height:64,bitsPerComponent:8,bytesPerRow:256,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!;c.interpolationQuality = .medium;c.draw(image,in:CGRect(x:0,y:0,width:64,height:64));return b }
 static func main() async throws {
 let asset=AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1])), duration=try await asset.load(.duration); let track=try await asset.loadTracks(withMediaType:.video)[0], size=try await track.load(.naturalSize)
 print("duration",duration.seconds,"size",size)
 guard abs(duration.seconds-9.5)<0.05 else {fatalError("duration mismatch")}
 let gen=AVAssetImageGenerator(asset:asset);gen.requestedTimeToleranceBefore = .zero;gen.requestedTimeToleranceAfter = .zero
 let ref=try await gen.image(at:CMTime(seconds:4.5,preferredTimescale:600));let expected=sample(ref.image)
 for time in [2.9,3.0,3.1,4.5,6.4,6.5,6.6] {let f=try await gen.image(at:CMTime(seconds:time,preferredTimescale:600));let values=sample(f.image); var difference=0,lum=0;for i in stride(from:0,to:values.count,by:4){for j in 0..<3{difference += abs(Int(values[i+j])-Int(expected[i+j]));lum += Int(values[i+j])}};let mae=Double(difference)/Double(64*64*3);let mean=Double(lum)/Double(64*64*3);print("request",time,"actual",f.actualTime.seconds,"maeToPhoto",mae,"mean",mean);if [3.0,3.1,4.5,6.4].contains(time) {guard mae < 8 && mean > 15 else{fatalError("photo missing or changed")}};if [2.9,6.5,6.6].contains(time) {guard mae > 15 else {fatalError("boundary mismatch")}} }
 print("PASS decoded photo interval and boundary distinction")
 }
}
