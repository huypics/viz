#if DEBUG
import Foundation
import AVFoundation
import QuartzCore
import MachO

/// Simulator diagnostic: sequential seek completion times, not touch/display latency.
@MainActor enum TimelineSeekStressProbe {
    private static func residentBytes() -> UInt64? {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? info.resident_size : nil
    }
    static func run(player: AVPlayer) async -> Bool {
        let first = residentBytes()
        var samples: [Double] = [], successes = 0, failures = 0
        var maxRSS = first ?? 0
        var itemErrors = 0
        for i in 0..<100 {
            if i % 20 == 0 { player.play() }
            if i % 20 == 2 { player.pause() }
            let index = i / 2
            let seconds: Double
            switch i % 10 {
            case 0: seconds = 179.8
            case 1: seconds = 180.1
            default: seconds = i % 2 == 0 ? Double((index * 29) % 178) + 0.25 : Double((177 - (index * 23) % 178)) + 0.75
            }
            let start = CACurrentMediaTime()
            let ok = await player.seek(to: CMTime(seconds: seconds, preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
            samples.append((CACurrentMediaTime() - start) * 1000)
            if ok { successes += 1 } else { failures += 1 }
            if player.currentItem?.error != nil { itemErrors += 1 }
            maxRSS = max(maxRSS, residentBytes() ?? 0)
        }
        player.pause()
        let sorted = samples.sorted()
        let result: [String: Any] = ["attempts": samples.count, "completed": successes, "failed": failures,
            "medianMs": sorted[sorted.count / 2], "p95Ms": sorted[Int(Double(sorted.count - 1) * 0.95)],
            "maxMs": sorted.last ?? 0, "initialRSSBytes": first ?? 0, "maxSampledRSSBytes": maxRSS,
            "finalRSSBytes": residentBytes() ?? 0, "itemErrorSamples": itemErrors]
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: dir.appendingPathComponent("seek-stress.json"), options: .atomic)
        }
        return successes == 100 && failures == 0 && itemErrors == 0
    }
}
#endif
