import Foundation

/// Handle for work scheduled through `MainThreadScheduling`.
protocol SchedulerCancellable {
    /// Prevents the scheduled work from running. Safe to call after the work
    /// has already run or been cancelled.
    func cancel()
}

/// Delayed execution on the main thread, injectable so debounce and timeout
/// logic can be driven deterministically from tests instead of real time.
protocol MainThreadScheduling {
    /// Runs `work` on the main queue after `delay` seconds unless the
    /// returned handle is cancelled first.
    func schedule(after delay: TimeInterval, _ work: @escaping () -> Void) -> SchedulerCancellable
}

extension DispatchWorkItem: SchedulerCancellable {}

/// Production scheduler backed by `DispatchQueue.main.asyncAfter`.
struct MainQueueScheduler: MainThreadScheduling {
    func schedule(after delay: TimeInterval, _ work: @escaping () -> Void) -> SchedulerCancellable {
        let item = DispatchWorkItem(block: work)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        return item
    }
}
