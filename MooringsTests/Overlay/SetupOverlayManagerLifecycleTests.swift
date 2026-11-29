import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayManagerLifecycleTests: XCTestCase {
    private let w1 = ManagerFixtures.window(9101)
    private let w2 = ManagerFixtures.window(9102)

    func test_start_withWindows_createsOverlayPerWindowWithInitialLockState() {
        let h = ManagerHarness()
        h.start([w1, w2], locked: [9102])
        XCTAssertEqual(h.madeWith.map(\.window), [w1, w2])
        XCTAssertEqual(h.madeWith.map(\.isLocked), [false, true])
    }

    func test_start_withWindows_showsEachOverlay() {
        let h = ManagerHarness()
        h.start([w1, w2])
        XCTAssertEqual(h.overlays.map(\.showCount), [1, 1])
    }

    func test_start_withWindows_observesEachWindowWithElementAndPid() {
        let h = ManagerHarness()
        h.start([w1, w2])
        XCTAssertEqual(h.observer.calls.map(\.processIdentifier), [9101, 9102])
        XCTAssertTrue(h.observer.calls[safe: 0].map { CFEqual($0.window, w1.element) } ?? false)
        XCTAssertTrue(h.observer.calls[safe: 1].map { CFEqual($0.window, w2.element) } ?? false)
    }

    func test_start_withWindows_schedulesOnePollAtInterval() {
        let h = ManagerHarness(pollInterval: 0.25)
        h.start([w1, w2])
        XCTAssertEqual(h.scheduler.scheduledDelays, [0.25])
        XCTAssertEqual(h.scheduler.pendingCount, 1)
    }

    func test_start_withWindows_setsIsRunning() {
        let h = ManagerHarness()
        h.start([w1])
        XCTAssertTrue(h.manager.isRunning)
    }

    func test_start_whileRunning_closesOldOverlaysAndInvalidatesOldObservations() {
        let h = ManagerHarness()
        h.start([w1, w2])
        h.start([w1])
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.overlay(1).closeCount, 1)
        XCTAssertEqual(h.observer.observation(0).invalidateCount, 1)
        XCTAssertEqual(h.observer.observation(1).invalidateCount, 1)
        XCTAssertEqual(h.manager.currentStates().count, 1)
    }

    func test_start_whileRunning_leavesOnlyOnePendingPoll() {
        let h = ManagerHarness()
        h.start([w1])
        h.start([w1])
        XCTAssertEqual(h.scheduler.pendingCount, 1)
    }

    func test_stop_whileRunning_cancelsPollInvalidatesAndClosesEverything() {
        let h = ManagerHarness()
        h.start([w1, w2])
        h.manager.stop()
        XCTAssertEqual(h.scheduler.pendingCount, 0)
        XCTAssertEqual(h.observer.observations.map(\.invalidateCount), [1, 1])
        XCTAssertEqual(h.overlays.map(\.closeCount), [1, 1])
        XCTAssertEqual(h.manager.currentStates(), [])
        XCTAssertFalse(h.manager.isRunning)
    }

    func test_stop_calledTwice_isIdempotent() {
        let h = ManagerHarness()
        h.start([w1])
        h.manager.stop()
        h.manager.stop()
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.observer.observation(0).invalidateCount, 1)
        XCTAssertFalse(h.manager.isRunning)
    }

    func test_callbacks_fromEarlierSession_areNoOpsAfterRestart() throws {
        let h = ManagerHarness()
        h.start([w1])
        let staleCall = try XCTUnwrap(h.observer.calls[safe: 0])
        h.start([w1])
        h.reader.set(ManagerFixtures.properties(frame: ManagerFixtures.frameB), for: w1)

        staleCall.onChange()
        staleCall.onDestroyed()

        XCTAssertEqual(h.overlay(1).updates, [], "stale onChange must not drive the new session's overlay")
        XCTAssertEqual(h.overlay(1).closeCount, 0, "stale onDestroyed must not remove the new session's window")
        XCTAssertEqual(h.manager.currentStates().count, 1)
    }

    func test_lockToggle_afterStop_leavesStateEmpty() {
        let h = ManagerHarness()
        h.start([w1])
        let overlay = h.overlay(0)
        h.manager.stop()

        overlay.simulateToggle()

        XCTAssertEqual(h.manager.currentStates(), [])
    }

    func test_stop_whenNeverStarted_doesNothing() {
        let h = ManagerHarness()
        h.manager.stop()
        XCTAssertFalse(h.manager.isRunning)
        XCTAssertEqual(h.scheduler.pendingCount, 0)
    }

    func test_callbacks_afterStop_areNoOps() throws {
        let h = ManagerHarness()
        h.start([w1])
        let call = try XCTUnwrap(h.observer.calls[safe: 0])
        h.manager.stop()
        h.reader.set(ManagerFixtures.properties(frame: ManagerFixtures.frameB), for: w1)
        call.onChange()
        call.onDestroyed()
        XCTAssertEqual(h.overlay(0).updates, [])
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.manager.currentStates(), [])
    }

    func test_poll_afterStop_doesNotRun() {
        let h = ManagerHarness()
        h.start([w1])
        h.manager.stop()
        h.scheduler.advance(by: 5)
        XCTAssertEqual(h.overlay(0).updates, [])
        XCTAssertEqual(h.scheduler.pendingCount, 0)
    }

    func test_start_withNilObservation_stillTracksWindowByPolling() {
        let h = ManagerHarness()
        h.observer.returnsNil = true
        h.start([w1])
        h.reader.set(ManagerFixtures.properties(frame: ManagerFixtures.frameB), for: w1)
        h.scheduler.advance(by: 0.5)
        XCTAssertEqual(h.overlay(0).updates, [ManagerFixtures.frameB])
        XCTAssertEqual(h.manager.currentStates().count, 1)
    }
}
