import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayManagerTrackingTests: XCTestCase {
    private let w1 = ManagerFixtures.window(9201)
    private let w2 = ManagerFixtures.window(9202)
    private let frameB = ManagerFixtures.frameB

    func test_poll_frameChanged_updatesOverlayAndStoresFrame() {
        let h = ManagerHarness()
        h.start([w1])
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w1)
        h.scheduler.advance(by: 0.5)
        XCTAssertEqual(h.overlay(0).updates, [frameB])
        XCTAssertEqual(h.manager.currentStates().first?.window.frame, frameB)
    }

    func test_poll_frameUnchanged_makesNoUpdateCall() {
        let h = ManagerHarness()
        h.start([w1])
        h.scheduler.advance(by: 0.5)
        XCTAssertEqual(h.overlay(0).updates, [])
    }

    func test_poll_frameChangedOnce_doesNotUpdateAgainOnNextTick() {
        let h = ManagerHarness()
        h.start([w1])
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w1)
        h.scheduler.advance(by: 1.0)
        XCTAssertEqual(h.overlay(0).updates, [frameB])
    }

    func test_poll_propertiesNil_removesWindow() {
        let h = ManagerHarness()
        h.start([w1, w2])
        h.reader.set(nil, for: w1)
        h.scheduler.advance(by: 0.5)
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.observer.observation(0).invalidateCount, 1)
        XCTAssertEqual(h.overlay(1).closeCount, 0)
        XCTAssertEqual(h.manager.currentStates().map(\.window.processIdentifier), [9202])
    }

    func test_poll_windowMinimized_removesWindow() {
        let h = ManagerHarness()
        h.start([w1])
        h.reader.set(ManagerFixtures.properties(frame: w1.frame, minimized: true), for: w1)
        h.scheduler.advance(by: 0.5)
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.observer.observation(0).invalidateCount, 1)
        XCTAssertEqual(h.manager.currentStates(), [])
    }

    func test_poll_threeIntervals_runsThreeTicks() {
        let h = ManagerHarness()
        h.start([w1])
        h.scheduler.advance(by: 0.5)
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w1)
        h.scheduler.advance(by: 0.5)
        h.reader.set(ManagerFixtures.properties(frame: ManagerFixtures.frameA), for: w1)
        h.scheduler.advance(by: 0.5)
        XCTAssertEqual(h.overlay(0).updates, [frameB, ManagerFixtures.frameA])
        XCTAssertEqual(h.scheduler.pendingCount, 1)
    }

    func test_onChange_frameChanged_refreshesOnlyThatWindow() throws {
        let h = ManagerHarness()
        h.start([w1, w2])
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w1)
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w2)
        try XCTUnwrap(h.observer.calls[safe: 0]).onChange()
        XCTAssertEqual(h.overlay(0).updates, [frameB])
        XCTAssertEqual(h.overlay(1).updates, [])
    }

    func test_onChange_windowMinimized_removesWindow() throws {
        let h = ManagerHarness()
        h.start([w1, w2])
        h.reader.set(ManagerFixtures.properties(frame: w1.frame, minimized: true), for: w1)
        try XCTUnwrap(h.observer.calls[safe: 0]).onChange()
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.manager.currentStates().map(\.window.processIdentifier), [9202])
    }

    func test_onDestroyed_removesWindow() throws {
        let h = ManagerHarness()
        h.start([w1, w2])
        try XCTUnwrap(h.observer.calls[safe: 0]).onDestroyed()
        XCTAssertEqual(h.overlay(0).closeCount, 1)
        XCTAssertEqual(h.observer.observation(0).invalidateCount, 1)
        XCTAssertEqual(h.manager.currentStates().map(\.window.processIdentifier), [9202])
    }

    func test_onChange_afterWindowRemoved_isNoOp() throws {
        let h = ManagerHarness()
        h.start([w1])
        try XCTUnwrap(h.observer.calls[safe: 0]).onDestroyed()
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w1)
        try XCTUnwrap(h.observer.calls[safe: 0]).onChange()
        XCTAssertEqual(h.overlay(0).updates, [])
        XCTAssertEqual(h.overlay(0).closeCount, 1)
    }

    func test_lockToggle_isReflectedInCurrentStates() {
        let h = ManagerHarness()
        h.start([w1, w2])
        h.overlay(1).simulateToggle()
        XCTAssertEqual(h.manager.currentStates().map(\.isLocked), [false, true])
    }

    func test_currentStates_keepsStartOrderAndLatestFrames() {
        let h = ManagerHarness()
        h.start([w1, w2], locked: [9201])
        h.reader.set(ManagerFixtures.properties(frame: frameB), for: w2)
        h.scheduler.advance(by: 0.5)
        let states = h.manager.currentStates()
        XCTAssertEqual(states.map(\.window.processIdentifier), [9201, 9202])
        XCTAssertEqual(states.map(\.window.frame), [w1.frame, frameB])
        XCTAssertEqual(states.map(\.isLocked), [true, false])
    }
}
