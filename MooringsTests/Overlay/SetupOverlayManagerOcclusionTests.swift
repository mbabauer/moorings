import CoreGraphics
import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayManagerOcclusionTests: XCTestCase {
    private var harness: ManagerHarness!

    override func setUp() async throws {
        try await super.setUp()
        harness = ManagerHarness()
    }

    private func rect(_ frame: WindowFrame) -> CGRect {
        CGRect(origin: frame.origin, size: frame.size)
    }

    private func entry(_ number: CGWindowID, pid: pid_t, _ frame: WindowFrame) -> WindowStackEntry {
        WindowStackEntry(windowNumber: number, ownerProcessIdentifier: pid, layer: 0, alpha: 1, bounds: rect(frame))
    }

    private func cover(_ number: CGWindowID, over frame: WindowFrame) -> WindowStackEntry {
        WindowStackEntry(
            windowNumber: number,
            ownerProcessIdentifier: 77,
            layer: 0,
            alpha: 1,
            bounds: rect(frame).insetBy(dx: -5, dy: -5)
        )
    }

    func test_start_appliesRegionsToEveryOverlay() {
        // The second window sits well clear of the cover, so only the first is hidden.
        let clearFrame = WindowFrame(origin: CGPoint(x: 1000, y: 20), size: CGSize(width: 400, height: 250))
        let first = ManagerFixtures.window(1, frame: ManagerFixtures.frameA)
        let second = ManagerFixtures.window(2, frame: clearFrame)
        harness.stackReader.stack = [
            cover(10, over: ManagerFixtures.frameA),
            entry(11, pid: 1, ManagerFixtures.frameA),
            entry(12, pid: 2, clearFrame),
        ]
        harness.start([first, second])
        XCTAssertEqual(harness.overlay(0).regions, [.visible([])])
        XCTAssertEqual(harness.overlay(1).regions, [.visible([rect(clearFrame)])])
    }

    func test_start_unmatchedWindow_getsUnknownRegion() {
        harness.stackReader.stack = []
        harness.start([ManagerFixtures.window(1)])
        XCTAssertEqual(harness.overlay(0).regions, [.unknown])
    }

    func test_start_readsStackOnce() {
        harness.start([ManagerFixtures.window(1), ManagerFixtures.window(2, frame: ManagerFixtures.frameB)])
        XCTAssertEqual(harness.stackReader.readCount, 1)
    }

    func test_pollTick_stackChanged_recomputesRegions() {
        let first = ManagerFixtures.window(1)
        harness.stackReader.stack = [entry(11, pid: 1, ManagerFixtures.frameA)]
        harness.start([first])
        harness.stackReader.stack = [cover(10, over: ManagerFixtures.frameA), entry(11, pid: 1, ManagerFixtures.frameA)]
        harness.scheduler.advance(by: 0.5)
        XCTAssertEqual(harness.overlay(0).regions, [.visible([rect(ManagerFixtures.frameA)]), .visible([])])
    }

    func test_pollTick_readsStackOncePerRecompute() {
        harness.start([ManagerFixtures.window(1), ManagerFixtures.window(2, frame: ManagerFixtures.frameB)])
        harness.scheduler.advance(by: 0.5)
        XCTAssertEqual(harness.stackReader.readCount, 2)
    }

    func test_onChange_recomputesRegionsForOtherWindows() {
        let first = ManagerFixtures.window(1, frame: ManagerFixtures.frameA)
        let second = ManagerFixtures.window(2, frame: ManagerFixtures.frameB)
        harness.stackReader.stack = [
            entry(11, pid: 1, ManagerFixtures.frameA),
            entry(12, pid: 2, ManagerFixtures.frameB),
        ]
        harness.start([first, second])
        let before = harness.overlay(1).regions.count
        harness.reader.set(ManagerFixtures.properties(frame: ManagerFixtures.frameB), for: second)
        harness.observer.calls[safe: 0]?.onChange()
        harness.scheduler.advance(by: 0.1)
        XCTAssertEqual(harness.overlay(1).regions.count, before + 1)
        XCTAssertEqual(harness.stackReader.readCount, 2)
    }

    func test_onChange_movedWindow_usesRefreshedFrameForMatching() {
        let first = ManagerFixtures.window(1, frame: ManagerFixtures.frameA)
        let moved = WindowFrame(origin: CGPoint(x: 500, y: 400), size: CGSize(width: 300, height: 200))
        harness.stackReader.stack = [entry(11, pid: 1, moved)]
        harness.start([first])
        XCTAssertEqual(harness.overlay(0).regions, [.unknown])
        harness.reader.set(ManagerFixtures.properties(frame: moved), for: first)
        harness.observer.calls[safe: 0]?.onChange()
        harness.scheduler.advance(by: 0.1)
        XCTAssertEqual(harness.overlay(0).regions.last, .visible([rect(moved)]))
    }

    func test_onChange_burst_readsStackOnceAfterCoalesceInterval() {
        harness.start([ManagerFixtures.window(1)])
        let reads = harness.stackReader.readCount
        for _ in 0..<5 {
            harness.observer.calls[safe: 0]?.onChange()
        }
        XCTAssertEqual(harness.stackReader.readCount, reads)
        harness.scheduler.advance(by: 0.1)
        XCTAssertEqual(harness.stackReader.readCount, reads + 1)
    }

    func test_onChange_updatesFrameImmediatelyWithoutReadingStack() {
        let first = ManagerFixtures.window(1)
        harness.start([first])
        let reads = harness.stackReader.readCount
        harness.reader.set(ManagerFixtures.properties(frame: ManagerFixtures.frameB), for: first)
        harness.observer.calls[safe: 0]?.onChange()
        XCTAssertEqual(harness.overlay(0).updates, [ManagerFixtures.frameB])
        XCTAssertEqual(harness.stackReader.readCount, reads)
    }

    func test_onChange_afterCoalescedRecompute_schedulesAnotherOnNextChange() {
        harness.start([ManagerFixtures.window(1)])
        let reads = harness.stackReader.readCount
        harness.observer.calls[safe: 0]?.onChange()
        harness.scheduler.advance(by: 0.1)
        harness.observer.calls[safe: 0]?.onChange()
        harness.scheduler.advance(by: 0.1)
        XCTAssertEqual(harness.stackReader.readCount, reads + 2)
    }

    func test_onChange_pendingRecomputeThenStop_nothingRuns() {
        harness.start([ManagerFixtures.window(1)])
        harness.observer.calls[safe: 0]?.onChange()
        let reads = harness.stackReader.readCount
        harness.manager.stop()
        harness.scheduler.advance(by: 1)
        XCTAssertEqual(harness.stackReader.readCount, reads)
    }

    func test_pollTick_absorbsPendingCoalescedRecompute() {
        harness.start([ManagerFixtures.window(1)])
        let reads = harness.stackReader.readCount
        harness.scheduler.advance(by: 0.4)
        harness.observer.calls[safe: 0]?.onChange()
        // Both fall due at t=0.5; the poll was scheduled first, so it runs first and absorbs the other.
        harness.scheduler.advance(by: 0.1)
        XCTAssertEqual(harness.stackReader.readCount, reads + 1)
        XCTAssertEqual(harness.scheduler.pendingCount, 1)
    }

    func test_recompute_removedWindow_isExcluded() {
        let first = ManagerFixtures.window(1, frame: ManagerFixtures.frameA)
        let second = ManagerFixtures.window(2, frame: ManagerFixtures.frameB)
        harness.stackReader.stack = [
            entry(11, pid: 1, ManagerFixtures.frameA),
            entry(12, pid: 2, ManagerFixtures.frameB),
        ]
        harness.start([first, second])
        harness.observer.calls[safe: 0]?.onDestroyed()
        let removedCount = harness.overlay(0).regions.count
        harness.scheduler.advance(by: 0.5)
        XCTAssertEqual(harness.overlay(0).regions.count, removedCount)
        XCTAssertEqual(harness.overlay(1).regions.count, 2)
    }

    func test_stop_noFurtherRecompute() {
        harness.start([ManagerFixtures.window(1)])
        let reads = harness.stackReader.readCount
        let applied = harness.overlay(0).regions.count
        let onChange = harness.observer.calls[safe: 0]?.onChange
        harness.manager.stop()
        onChange?()
        harness.scheduler.advance(by: 0.5)
        XCTAssertEqual(harness.stackReader.readCount, reads)
        XCTAssertEqual(harness.overlay(0).regions.count, applied)
    }
}
