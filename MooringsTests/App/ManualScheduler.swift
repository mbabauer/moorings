import Foundation
@testable import Moorings

/// Deterministic `MainThreadScheduling` test double. Nothing runs until a
/// test calls `advance(by:)`, so debounce and timeout logic can be driven
/// without sleeping or waiting on real time.
final class ManualScheduler: MainThreadScheduling {
    final class Item: SchedulerCancellable {
        let delay: TimeInterval
        fileprivate let dueTime: TimeInterval
        fileprivate let work: () -> Void
        fileprivate(set) var isCancelled = false
        fileprivate(set) var hasRun = false

        fileprivate init(delay: TimeInterval, dueTime: TimeInterval, work: @escaping () -> Void) {
            self.delay = delay
            self.dueTime = dueTime
            self.work = work
        }

        func cancel() {
            isCancelled = true
        }
    }

    private(set) var items: [Item] = []
    private var now: TimeInterval = 0

    /// Delay of every item ever scheduled, in scheduling order.
    var scheduledDelays: [TimeInterval] {
        items.map(\.delay)
    }

    /// Items that are neither cancelled nor already run.
    var pendingCount: Int {
        items.filter { !$0.isCancelled && !$0.hasRun }.count
    }

    func schedule(after delay: TimeInterval, _ work: @escaping () -> Void) -> SchedulerCancellable {
        let item = Item(delay: delay, dueTime: now + delay, work: work)
        items.append(item)
        return item
    }

    /// Moves virtual time forward and runs every due, uncancelled item in
    /// due-time order (ties in scheduling order). Items scheduled by running
    /// work are honoured if they also fall inside the window.
    func advance(by interval: TimeInterval) {
        let target = now + interval
        while let next = items
            .filter({ !$0.isCancelled && !$0.hasRun && $0.dueTime <= target })
            .min(by: { $0.dueTime < $1.dueTime }) {
            now = max(now, next.dueTime)
            next.hasRun = true
            next.work()
        }
        now = target
    }
}
