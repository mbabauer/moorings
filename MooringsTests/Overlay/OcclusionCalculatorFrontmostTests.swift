import CoreGraphics
import XCTest
@testable import Moorings

final class OcclusionCalculatorFrontmostTests: XCTestCase {
    private let own: pid_t = 999
    private let frameA = WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300))
    private let frameB = WindowFrame(origin: CGPoint(x: 600, y: 100), size: CGSize(width: 400, height: 300))

    private func rect(_ frame: WindowFrame) -> CGRect {
        CGRect(origin: frame.origin, size: frame.size)
    }

    private func entry(_ number: CGWindowID, pid: pid_t, _ frame: WindowFrame, layer: Int = 0) -> WindowStackEntry {
        WindowStackEntry(windowNumber: number, ownerProcessIdentifier: pid, layer: layer, alpha: 1, bounds: rect(frame))
    }

    private func index(_ targets: [(pid_t, WindowFrame)], _ stack: [WindowStackEntry]) -> Int? {
        OcclusionCalculator.frontmostTargetIndex(
            targets: targets.map { (processIdentifier: $0.0, frame: $0.1) },
            stack: stack,
            ownProcessIdentifier: own
        )
    }

    func test_frontmostTargetIndex_frontmostTrackedWindow_isReturned() {
        let stack = [entry(1, pid: 2, frameB), entry(2, pid: 1, frameA)]
        XCTAssertEqual(index([(1, frameA), (2, frameB)], stack), 1)
    }

    func test_frontmostTargetIndex_untrackedWindowInFront_returnsNil() {
        let stack = [entry(1, pid: 50, frameB), entry(2, pid: 1, frameA)]
        XCTAssertNil(index([(1, frameA)], stack))
    }

    func test_frontmostTargetIndex_ownOverlayWindowsInFront_areSkipped() {
        let stack = [entry(1, pid: own, frameA), entry(2, pid: 1, frameA)]
        XCTAssertEqual(index([(1, frameA)], stack), 0)
    }

    func test_frontmostTargetIndex_nonZeroLayerInFront_isSkipped() {
        let stack = [entry(1, pid: 50, frameB, layer: 25), entry(2, pid: 1, frameA)]
        XCTAssertEqual(index([(1, frameA)], stack), 0)
    }

    func test_frontmostTargetIndex_emptyStack_returnsNil() {
        XCTAssertNil(index([(1, frameA)], []))
    }

    func test_frontmostTargetIndex_twoWindowsSamePid_resolvesMatchingFrame() {
        let stack = [entry(1, pid: 1, frameB), entry(2, pid: 1, frameA)]
        XCTAssertEqual(index([(1, frameA), (1, frameB)], stack), 1)
    }
}
