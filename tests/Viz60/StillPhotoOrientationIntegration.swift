import Foundation
import AVFoundation
import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers
@main struct StillPhotoOrientationIntegration {
 static func samples(_ image: CGImage) -> [(Int, Int, Int)] {
  let w=image.width,h=image.height;var data=[UInt8](repeating:0,count:w*h*4)
  let ctx=CGContext(data:&data,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
  return [(w/4,h/4),(3*w/4,h/4),(w/4,3*h/4),(3*w/4,3*h/4)].map { x,y in let k=(y*w+x)*4;return(Int(data[k]),Int(data[k+1]),Int(data[k+2])) }
 }
 static func main() async throws {
  let directory=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true);try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
  let ctx=CGContext(data:nil,width:160,height:90,bitsPerComponent:8,bytesPerRow:640,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  let colors:[CGColor]=[CGColor(red:1,green:0,blue:0,alpha:1),CGColor(red:0,green:1,blue:0,alpha:1),CGColor(red:0,green:0,blue:1,alpha:1),CGColor(red:1,green:1,blue:0,alpha:1)]
  for i in 0..<4 {ctx.setFillColor(colors[i]);ctx.fill(CGRect(x:(i%2)*80,y:(i/2)*45,width:80,height:45))}
  let heic = CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "heic"
  let file=directory.appendingPathComponent(heic ? "oriented.heic" : "oriented.jpg"), output=directory.appendingPathComponent("proxy.mp4")
  try? FileManager.default.removeItem(at:output)
  guard let dest=CGImageDestinationCreateWithURL(file as CFURL,(heic ? UTType.heic.identifier : UTType.jpeg.identifier) as CFString,1,nil) else { fatalError("Image encoder unavailable") }
  CGImageDestinationAddImage(dest,ctx.makeImage()!,[kCGImagePropertyOrientation:6,kCGImageDestinationLossyCompressionQuality:1] as CFDictionary)
  guard CGImageDestinationFinalize(dest) else {fatalError("jpeg")}
  let source=CIImage(contentsOf:file,options:[.applyOrientationProperty:false])!.oriented(forExifOrientation:6)
  let reference=CIContext().createCGImage(source,from:source.extent)!
  try await StillPhotoProxy.create(image:file,destination:output)
  let asset=AVURLAsset(url:output), track=try await asset.loadTracks(withMediaType:.video)[0], size=try await track.load(.naturalSize)
  guard Int(size.width)==90 && Int(size.height)==160 else {fatalError("EXIF geometry mismatch \(size)")}
  let frame=try await AVAssetImageGenerator(asset:asset).image(at:CMTime(seconds:1,preferredTimescale:600))
  let expected=samples(reference), actual=samples(frame.image)
  let errors=zip(expected,actual).flatMap { a,b in [abs(a.0-b.0),abs(a.1-b.1),abs(a.2-b.2)] }
  print("expected=\(expected) actual=\(actual) maxCornerError=\(errors.max()!) size=\(size)")
  guard errors.max()! <= 25 else {fatalError("EXIF orientation/color mismatch")}
  print("PASS \(heic ? "HEIC" : "JPEG") EXIF 90-degree orientation")
 }
}
