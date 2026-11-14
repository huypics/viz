import AppKit
import Foundation

/// Fixture-specific check of 50 screen captures. Before evaluating results,
/// even captures must show the blue GIF at the preview center (B > 0.7,
/// R < 0.32, G < 0.5); odd captures are after its three-second end and must
/// not satisfy that blue predicate. This does not verify the whole frame,
/// screen-presentation timing, playback audio or photo boundaries.
let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let manifest = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("manifest.json"))) as! [[String: Any]]
let entries = manifest[0]["attachments"] as! [[String: Any]]
var seen = Set<Int>(), failures = 0
for item in entries {
    let name = item["suggestedHumanReadableName"] as! String
    guard let match = name.range(of: #"gif-handoff-before-[0-9]+"#, options: .regularExpression),
          let index = Int(name[match].split(separator: "-").last!) else { continue }
    let path = directory.appendingPathComponent(item["exportedFileName"] as! String)
    guard let bitmap = NSBitmapImageRep(data: try Data(contentsOf: path)), bitmap.pixelsWide == 1206, bitmap.pixelsHigh == 2622,
          let color = bitmap.colorAt(x: 603, y: 770)?.usingColorSpace(.sRGB) else { fatalError("Unexpected screenshot geometry") }
    let blue = color.blueComponent > 0.7 && color.redComponent < 0.32 && color.greenComponent < 0.5
    if blue != index.isMultiple(of: 2) { print("MISMATCH index=\(index) RGB=\(color.redComponent),\(color.greenComponent),\(color.blueComponent)"); failures += 1 }
    seen.insert(index)
}
print("screens=\(seen.count) failures=\(failures) expected=50")
guard seen == Set(0..<50), failures == 0 else { fatalError("GIF visibility samples failed") }
print("PASS fixture-specific center-pixel GIF visibility samples")
