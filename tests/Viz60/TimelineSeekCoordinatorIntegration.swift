import Foundation
import CoreMedia
@main struct TimelineSeekCoordinatorIntegration {
 @MainActor static func main() {
  var calls: [Double] = [], completions: [@MainActor (Bool) -> Void] = [], states: [Bool] = [], outcomes: [Bool] = []
  let coordinator = TimelineSeekCoordinator(seek: { time, done in calls.append(time.seconds); completions.append(done) }, activeChanged: { states.append($0) }, settled: { outcomes.append($0) })
  func t(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }
  coordinator.request(t(1)); coordinator.request(t(2)); coordinator.request(t(3))
  precondition(calls == [1] && states == [true])
  completions[0](false)
  precondition(calls == [1,3] && coordinator.active && outcomes.isEmpty)
  coordinator.invalidate(); coordinator.request(t(4))
  completions[1](true)
  precondition(coordinator.active && calls == [1,3,4])
  completions[2](true)
  precondition(!coordinator.active && states == [true,false,true,false] && outcomes == [true])
  let failed = calls.count
  coordinator.request(t(5)); completions[failed](false)
  precondition(!coordinator.active && outcomes == [true,false])
  let beforeRapid = calls.count
  for index in 0..<100 { coordinator.request(t(Double(index))) }
  precondition(calls.count == beforeRapid + 1 && calls.last == 0)
  completions[beforeRapid](true)
  precondition(calls.count == beforeRapid + 2 && calls.last == 99)
  completions[beforeRapid + 1](true)
  precondition(!coordinator.active)
  for index in 0..<200 {
   let before = calls.count
   coordinator.request(t(Double(index)))
   precondition(calls.count == before + 1)
   completions[before](true)
   precondition(!coordinator.active)
  }
  print("PASS latest seek coalescing and replaced-item callback isolation")
 }
}
