import Foundation
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreGraphics

// pics | One editable standard .cube file for each film preset.
// The caller's Core Image graph (soft, grain, tone, AI, intensity) stays intact.
// Load each LUT once, on demand. Use the same cached tables for preview and export.
nonisolated enum VizVideoLUTLibrary {
    private struct LUT {
        let dimension: Int
        let rgbaFloatData: Data
        let isIdentity: Bool
    }

    // LUTs can be parsed by the low-priority thumbnail renderer while the user
    // scrolls. Keep the shared cache synchronized without involving MainActor.
    private final class Storage: @unchecked Sendable {
        let lock = NSLock()
        var cache: [String: LUT] = [:]
        var loadingLocks: [String: NSLock] = [:]
        var failed: Set<String> = []
    }

    private static let storage = Storage()

    static func apply(_ image: CIImage, named name: String, inSRGB: Bool = false) -> CIImage {
        guard let lut = load(named: name) else { return image }
        // An untouched neutral authoring LUT must NOT clip extended-range
        // highlights or negative channel values on the original CIImage.
        if lut.isIdentity { return image }
        if inSRGB {
            // Preserve Pearl PQ's prior sRGB-encoded cinematic LUT interpretation.
            let filter = CIFilter.colorCubeWithColorSpace()
            filter.inputImage = image
            filter.cubeDimension = Float(lut.dimension)
            filter.cubeData = lut.rgbaFloatData
            filter.colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
            filter.extrapolate = false
            return (filter.outputImage ?? image).cropped(to: image.extent)
        } else {
            // Use the same CIColorCube implementation as the original generated
            // Green Hill / Ancient Town / Cenchrus LUTs.
            let filter = CIFilter.colorCube()
            filter.inputImage = image
            filter.cubeDimension = Float(lut.dimension)
            filter.cubeData = lut.rgbaFloatData
            return (filter.outputImage ?? image).cropped(to: image.extent)
        }
    }

    private static func load(named name: String) -> LUT? {
        storage.lock.lock()
        if let cached = storage.cache[name] {
            storage.lock.unlock()
            return cached
        }
        if storage.failed.contains(name) {
            storage.lock.unlock()
            return nil
        }
        let loadingLock = storage.loadingLocks[name] ?? NSLock()
        storage.loadingLocks[name] = loadingLock
        storage.lock.unlock()

        // Parsing another thumbnail's LUT must not hold the entire cache lock.
        // A per-name lock still ensures one parse for concurrent same-LUT loads.
        loadingLock.lock()
        defer { loadingLock.unlock() }
        storage.lock.lock()
        let cached = storage.cache[name]
        let failed = storage.failed.contains(name)
        storage.lock.unlock()
        if let cached { return cached }
        if failed { return nil }

        #if DEBUG
        let parseStarted = ProcessInfo.processInfo.arguments.contains("-TraceLUTParsing")
            ? CFAbsoluteTimeGetCurrent() : nil
        #endif
        guard let url = Bundle.main.url(forResource: name, withExtension: "cube", subdirectory: "LUTs"),
              let contents = try? String(contentsOf: url, encoding: .utf8),
              let parsed = parseCube(contents)
        else {
            storage.lock.lock()
            storage.failed.insert(name)
            storage.lock.unlock()
            NSLog("[Viz] Missing or invalid LUT: %@.cube. Check the Viz LUT resources.", name)
            return nil
        }
        storage.lock.lock()
        storage.cache[name] = parsed
        storage.lock.unlock()
        #if DEBUG
        if let parseStarted {
            let milliseconds = (CFAbsoluteTimeGetCurrent() - parseStarted) * 1000
            let fingerprint = parsed.rgbaFloatData.reduce(UInt64(14_695_981_039_346_656_037)) {
                ($0 ^ UInt64($1)) &* 1_099_511_628_211
            }
            NSLog("[LUT PARSE] %@ %.2fms bytes=%d", name,
                  milliseconds, parsed.rgbaFloatData.count)
            NSLog("[LUT TABLE] %@ %016llx", name, fingerprint)
        }
        #endif
        return parsed
    }

    // Standard Resolve/Adobe .cube, 3D only; RGB values and domain in [0,1].
    // Red changes fastest, then green, then blue: CIColorCube-compatible order.
    private static func parseCube(_ contents: String) -> LUT? {
        var dimension: Int?
        var values = [Float32]()
        var minDomain = [Float](repeating: 0, count: 3)
        var maxDomain = [Float](repeating: 1, count: 3)

        let byteCount = contents.utf8.count
        let valid = contents.withCString { bytes -> Bool in
            var position = 0
            while position < byteCount {
                let lineStart = position
                while position < byteCount && bytes[position] != 10 && bytes[position] != 13 {
                    position += 1
                }
                let physicalEnd = position
                while position < byteCount && (bytes[position] == 10 || bytes[position] == 13) {
                    position += 1
                }
                var lineEnd = lineStart
                while lineEnd < physicalEnd && bytes[lineEnd] != 35 { lineEnd += 1 }
                var start = lineStart
                while start < lineEnd && (bytes[start] == 32 || bytes[start] == 9) { start += 1 }
                guard start < lineEnd else { continue }
                let firstByte = UInt8(bitPattern: bytes[start])
                if (48...57).contains(firstByte) || firstByte == 43 || firstByte == 45 || firstByte == 46 {
                    guard let size = dimension, values.count < size * size * size * 4,
                          let (r, g, b) = parseRGB(bytes + start, end: bytes + lineEnd) else { return false }
                    values.append(min(1, max(0, r)))
                    values.append(min(1, max(0, g)))
                    values.append(min(1, max(0, b)))
                    values.append(1.0)
                    continue
                }
                let line = String(bytes: UnsafeBufferPointer(start: bytes + start,
                                                               count: lineEnd - start).map(UInt8.init(bitPattern:)),
                                  encoding: .utf8) ?? ""
                let parts = line.split(whereSeparator: \.isWhitespace)
                guard let first = parts.first else { continue }
                let directive = first.uppercased()
                switch directive {
                case "TITLE":
                    continue
                case "LUT_3D_SIZE":
                    guard dimension == nil, parts.count == 2,
                          let size = Int(parts[1]), (2...65).contains(size) else { return false }
                    dimension = size
                    values.reserveCapacity(size * size * size * 4)
                case "DOMAIN_MIN", "DOMAIN_MAX":
                    guard parts.count == 4,
                          let r = Float(parts[1]), let g = Float(parts[2]), let b = Float(parts[3]),
                          r.isFinite, g.isFinite, b.isFinite else { return false }
                    if directive == "DOMAIN_MIN" {
                        minDomain = [r,g,b]
                    } else {
                        maxDomain = [r,g,b]
                    }
                case "LUT_1D_SIZE":
                    return false // 1D LUTs cannot be passed to CIColorCube
                default:
                    return false
                }
            }
            return true
        }
        guard valid, let size = dimension, values.count == size * size * size * 4,
              minDomain == [0, 0, 0], maxDomain == [1, 1, 1] else { return nil }
        // Exact pass-through when the .cube is an unchanged identity table.
        var isIdentity = true
        for index in 0..<(size * size * size) {
            let r = Float(index % size) / Float(size - 1)
            let g = Float((index / size) % size) / Float(size - 1)
            let b = Float(index / (size * size)) / Float(size - 1)
            let offset = index * 4
            if abs(values[offset] - r) > 0.000001 ||
               abs(values[offset + 1] - g) > 0.000001 ||
               abs(values[offset + 2] - b) > 0.000001 {
                isIdentity = false
                break
            }
        }
        return LUT(dimension: size,
                   rgbaFloatData: values.withUnsafeBytes { Data($0) },
                   isIdentity: isIdentity)
    }

    private static func parseRGB(_ start: UnsafePointer<CChar>, end: UnsafePointer<CChar>) -> (Float, Float, Float)? {
        var cursor = start
        var channels = (Float.zero, Float.zero, Float.zero)
        for channel in 0..<3 {
            while cursor < end && (cursor.pointee == 32 || cursor.pointee == 9) { cursor += 1 }
            guard cursor < end else { return nil }
            var next: UnsafeMutablePointer<CChar>?
            let value = strtof(cursor, &next)
            guard let next, next != cursor, UnsafePointer(next) <= end, value.isFinite else { return nil }
            if channel == 0 { channels.0 = value }
            else if channel == 1 { channels.1 = value }
            else { channels.2 = value }
            cursor = UnsafePointer(next)
        }
        while cursor < end && (cursor.pointee == 32 || cursor.pointee == 9) { cursor += 1 }
        return cursor == end ? channels : nil
    }
}
