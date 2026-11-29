import AppKit
import CoreGraphics
import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayManagerActiveTests: XCTestCase {
    private var harness: ManagerHarness!
    private let frameB = WindowFrame(origin: CGPoint(x: 700, y: 20), size: CGSize(width: 400, height: 250))

    override func setUp() async throws {
        try await super.setUp()
        harness = ManagerHarness()
    }

    private func entry(_ number: CGWindowID, pid: pid_t, _ frame: WindowFrame) -> WindowStackEntry {
        WindowStackEntry(
            windowNumber: number,
            ownerProcessIdentifier: pid,
            layer: 0,
            alpha: 1,
            bounds: CGRect(origin: frame.origin, size: frame.size)
        )
    }

    private func startTwoWindows(frontPID: pid_t) {
        let frameA = ManagerFixtures.frameA
        let entryA = entry(1, pid: 1, frameA)
        let entryB = entry(2, pid: 2, frameB)
        harness.stackReader.stack = frontPID == 1 ? [entryA, entryB] : [entryB, entryA]
        harness.start([ManagerFixtures.window(1, frame: frameA), ManagerFixtures.window(2, frame: frameB)])
    }

    private func postActivation() {
        harness.notificationCenter.post(name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    func test_start_marksFrontmostTrackedWindowActiveAndOthersInactive() {
        startTwoWindows(frontPID: 2)
        XCTAssertEqual(harness.overlay(0).activeStates, [false])
        XCTAssertEqual(harness.overlay(1).activeStates, [true])
    }

    func test_start_untrackedWindowInFront_marksAllInactive() {
        harness.stackReader.stack = [entry(9, pid: 50, frameB), entry(1, pid: 1, ManagerFixtures.frameA)]
        harness.start([ManagerFixtures.window(1)])
        XCTAssertEqual(harness.overlay(0).activeStates, [false])
    }

    func test_pollTick_stackChange_movesActiveState() {
        startTwoWindows(frontPID: 2)
        harness.stackReader.stack = [entry(1, pid: 1, ManagerFixtures.frameA), entry(2, pid: 2, frameB)]
        harness.scheduler.advance(by: 0.5)
        XCTAssertEqual(harness.overlay(0).activeStates.last, true)
        XCTAssertEqual(harness.overlay(1).activeStates.last, false)
    }

    func test_activationNotification_triggersRecompute() {
        startTwoWindows(frontPID: 2)
        let before = harness.stackReader.readCount
        harness.stackReader.stack = [entry(1, pid: 1, ManagerFixtures.frameA), entry(2, pid: 2, frameB)]
        postActivation()
        XCTAssertEqual(harness.stackReader.readCount, before + 1)
        XCTAssertEqual(harness.overlay(0).activeStates.last, true)
    }

    func test_activationNotification_afterStop_doesNotRecompute() {
        startTwoWindows(frontPID: 2)
        harness.manager.stop()
        let before = harness.stackReader.readCount
        postActivation()
        XCTAssertEqual(harness.stackReader.readCount, before)
    }

    func test_activationNotification_afterRestart_recomputesOnce() {
        startTwoWindows(frontPID: 2)
        startTwoWindows(frontPID: 2)
        let before = harness.stackReader.readCount
        postActivation()
        XCTAssertEqual(harness.stackReader.readCount, before + 1)
    }

    func test_start_readsStackOncePerRecompute() {
        startTwoWindows(frontPID: 2)
        XCTAssertEqual(harness.stackReader.readCount, 1)
    }
}
