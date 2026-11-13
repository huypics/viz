import CoreMedia
import Foundation

@main struct TimelineSampleIntervalIntegration {
    static func main() async throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        func t(_ value: Double) -> CMTime { CMTime(seconds: value, preferredTimescale: 600) }
        let cases: [(Double, Double, Bool)] = [(0, 0.1, true), (0, 0.7, false), (0.5, 1.2, true),
                                                (0.5, 1.4, false), (1.4, 1.5, true), (1.6, 2.4, true), (2.5, 2.9, true),
                                                (2.5, 2.999, true), (2.5, 3.0, false)]
        for (candidate, target, expected) in cases {
            let actual = try await TimelineSampleInterval.contains(url: url, candidate: t(candidate), target: t(target), sourceEnd: t(3))
            print("candidate=\(candidate) target=\(target) expected=\(expected) actual=\(actual)")
            guard actual == expected else { fatalError("Sample interval mismatch") }
        }
        print("PASS VFR source presentation intervals")
    }
}
