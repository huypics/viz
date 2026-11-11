// Synthetic Viz trim evidence only: outputs requested/decoded capture time and the strongest
// mint-colored vertical track-edge candidate. This is not a presentation timestamp probe.
// Run with: xcrun swift tests/visual_trim_scan.swift recording.mp4 start_seconds frame_count
// Coordinates and thresholds assume the 400x800 iPhone simulator fixture layout.
import AVFoundation
import CoreGraphics
import Foundation
let asset=AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1]))
let start=Double(CommandLine.arguments[2])!, count=Int(CommandLine.arguments[3])!
let g=AVAssetImageGenerator(asset:asset);g.appliesPreferredTrackTransform=true;g.maximumSize=CGSize(width:400,height:800);g.requestedTimeToleranceBefore = .zero;g.requestedTimeToleranceAfter = .zero
for i in 0..<count {
 let t=start+Double(i)/30;var actual=CMTime.invalid
 guard let img=try? g.copyCGImage(at:CMTime(seconds:t,preferredTimescale:600),actualTime:&actual) else {continue}
 let w=img.width,h=img.height;var b=[UInt8](repeating:0,count:w*h*4)
 guard let c=CGContext(data:&b,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{continue}
 c.draw(img,in:CGRect(x:0,y:0,width:w,height:h))
 var bestX = -1, best=0
 for x in 45..<min(185,w) {var n=0;for yy in 655..<min(710,h) {let y=yy;let j=(y*w+x)*4;let r=Int(b[j]),g=Int(b[j+1]),bl=Int(b[j+2]);if r<80 && g>120 && bl>75 && g>bl {n += 1}}
  if n>best {best=n;bestX=x}}
 print(String(format:"%.3f %.3f %d %d",t,actual.seconds,bestX,best))
}
