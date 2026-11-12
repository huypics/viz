import Foundation
import CoreMedia

/// Serializes player seeks and retains only the latest waiting position. A seek
/// callback establishes request completion, not decoded or displayed readiness.
@MainActor final class TimelineSeekCoordinator {
    typealias Seek = (CMTime, @escaping @MainActor (Bool) -> Void) -> Void
    private struct Request { let id: UInt64; let time: CMTime }
    private let seek: Seek
    private let activeChanged: (Bool) -> Void
    private let settled: (Bool) -> Void
    private(set) var active = false
    private var epoch: UInt64 = 0
    private var sequence: UInt64 = 0
    private var inFlight: Request?
    private var waiting: Request?
    init(seek: @escaping Seek, activeChanged: @escaping (Bool) -> Void, settled: @escaping (Bool) -> Void = { _ in }) {
        self.seek = seek; self.activeChanged = activeChanged; self.settled = settled
    }
    func request(_ time: CMTime) {
        guard time.isNumeric else { return }
        sequence &+= 1
        let request = Request(id: sequence, time: time)
        if !active { active = true; activeChanged(true) }
        if inFlight != nil { waiting = request } else { submit(request) }
    }
    /// Invalidate old-item callbacks before cancelling/replacing that item.
    func invalidate() {
        epoch &+= 1; inFlight = nil; waiting = nil
        if active { active = false; activeChanged(false) }
    }
    private func submit(_ request: Request) {
        let requestEpoch = epoch
        inFlight = request
        seek(request.time) { [weak self] finished in
            guard let self, self.epoch == requestEpoch, self.inFlight?.id == request.id else { return }
            self.inFlight = nil
            if let next = self.waiting { self.waiting = nil; self.submit(next) }
            else if self.active { self.active = false; self.activeChanged(false); self.settled(finished) }
        }
    }
}
