import CoreGraphics
import XCTest
@testable import Moorings

final class OcclusionCalculatorTests: XCTestCase {
    private let own: pid_t = 999
    private let target = WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300))
    private var targetRect: CGRect {
        CGRect(origin: target.origin, size: target.size)
    }

    private func entry(_ number: CGWindowID, pid: pid_t, rect: CGRect, layer: Int = 0) -> WindowStackEntry {
        WindowStackEntry(windowNumber: number, ownerProcessIdentifier: pid, layer: layer, alpha: 1, bounds: rect)
    }

    private func regions(
        _ targets: [(pid_t, WindowFrame)],
        _ stack: [WindowStackEntry],
        tolerance: CGFloat = 2
    ) -> [VisibleRegion] {
        OcclusionCalculator.visibleRegions(
            targets: targets.map { (processIdentifier: $0.0, frame: $0.1) },
            stack: stack,
            ownProcessIdentifier: own,
            matchTolerance: tolerance
        )
    }

    private func area(_ region: VisibleRegion) -> CGFloat? {
        guard case let .visible(rects) = region else { return nil }
        return rects.reduce(0) { $0 + $1.width * $1.height }
    }

    private func covers(_ region: VisibleRegion, _ point: CGPoint) -> Bool {
        guard case let .visible(rects) = region else { return false }
        return rects.contains { $0.contains(point) }
    }

    func test_visibleRegions_uncoveredWindow_isFullyVisible() {
        let result = regions([(10, target)], [entry(1, pid: 10, rect: targetRect)])
        XCTAssertEqual(area(result[safe: 0] ?? .unknown), 120_000)
    }

    func test_visibleRegions_coveredByWindowAbove_isEmptyVisible() {
        let stack = [entry(1, pid: 20, rect: targetRect.insetBy(dx: -10, dy: -10)), entry(2, pid: 10, rect: targetRect)]
        XCTAssertEqual(regions([(10, target)], stack), [.visible([])])
    }

    func test_visibleRegions_partiallyCovered_subtractsOccluder() {
        // Occluder covers the left 100pt of the target.
        let occluder = CGRect(x: 0, y: 0, width: 200, height: 600)
        let stack = [entry(1, pid: 20, rect: occluder), entry(2, pid: 10, rect: targetRect)]
        let result = regions([(10, target)], stack)
        let region = result[safe: 0] ?? .unknown
        XCTAssertEqual(area(region), 300 * 300)
        XCTAssertFalse(covers(region, CGPoint(x: 150, y: 200)))
        XCTAssertTrue(covers(region, CGPoint(x: 300, y: 200)))
    }

    func test_visibleRegions_windowBelow_doesNotOcclude() {
        let stack = [entry(1, pid: 10, rect: targetRect), entry(2, pid: 20, rect: targetRect.insetBy(dx: -10, dy: -10))]
        XCTAssertEqual(area(regions([(10, target)], stack)[safe: 0] ?? .unknown), 120_000)
    }

    func test_visibleRegions_ownOverlayWindowsAbove_areIgnored() {
        let stack = [
            entry(1, pid: own, rect: targetRect.insetBy(dx: -10, dy: -10), layer: 3),
            entry(2, pid: 10, rect: targetRect),
        ]
        XCTAssertEqual(area(regions([(10, target)], stack)[safe: 0] ?? .unknown), 120_000)
    }

    func test_visibleRegions_negativeLayerAbove_isIgnored() {
        let stack = [entry(1, pid: 20, rect: targetRect, layer: -1), entry(2, pid: 10, rect: targetRect)]
        XCTAssertEqual(area(regions([(10, target)], stack)[safe: 0] ?? .unknown), 120_000)
    }

    /// The Dock keeps a full-screen, alpha-1 window at layer 20; it already draws
    /// above the overlay, so treating it as an occluder would mask every overlay.
    func test_visibleRegions_layerAtOrAboveOverlayLevel_isIgnored() {
        let fullScreen = CGRect(x: 0, y: 0, width: 3840, height: 2160)
        let stack = [
            entry(1, pid: 30, rect: fullScreen, layer: 20),
            entry(2, pid: 40, rect: fullScreen, layer: 3),
            entry(3, pid: 10, rect: targetRect),
        ]
        XCTAssertEqual(area(regions([(10, target)], stack)[safe: 0] ?? .unknown), 120_000)
    }

    func test_visibleRegions_layerBelowOverlayLevel_occludes() {
        let stack = [entry(1, pid: 20, rect: targetRect, layer: 2), entry(2, pid: 10, rect: targetRect)]
        XCTAssertEqual(regions([(10, target)], stack), [.visible([])])
    }

    func test_visibleRegions_emptyOccluderRect_isIgnored() {
        let stack = [
            entry(1, pid: 20, rect: CGRect(x: 200, y: 200, width: 0, height: 0)),
            entry(2, pid: 10, rect: targetRect),
        ]
        XCTAssertEqual(area(regions([(10, target)], stack)[safe: 0] ?? .unknown), 120_000)
    }

    func test_visibleRegions_noMatchingEntry_isUnknown() {
        XCTAssertEqual(regions([(10, target)], [entry(1, pid: 20, rect: targetRect)]), [.unknown])
    }

    func test_visibleRegions_samePidDifferentFrame_isUnknown() {
        let stack = [entry(1, pid: 10, rect: targetRect.offsetBy(dx: 50, dy: 0))]
        XCTAssertEqual(regions([(10, target)], stack), [.unknown])
    }

    func test_visibleRegions_withinTolerance_matches() {
        let stack = [entry(1, pid: 10, rect: CGRect(x: 101.5, y: 98.5, width: 401.5, height: 298.5))]
        XCTAssertEqual(area(regions([(10, target)], stack)[safe: 0] ?? .unknown), 120_000)
    }

    func test_visibleRegions_beyondTolerance_isUnknown() {
        let stack = [entry(1, pid: 10, rect: targetRect.offsetBy(dx: 3, dy: 0))]
        XCTAssertEqual(regions([(10, target)], stack), [.unknown])
    }

    func test_visibleRegions_samePidIdenticalFrames_claimDistinctEntries() {
        // Entry 1 is above entry 2: the first target claims 1 and is fully visible;
        // the second claims 2 and is fully covered by 1.
        let stack = [entry(1, pid: 10, rect: targetRect), entry(2, pid: 10, rect: targetRect)]
        XCTAssertEqual(regions([(10, target), (10, target)], stack), [.visible([targetRect]), .visible([])])
    }

    func test_visibleRegions_multipleTargets_keepTargetOrder() {
        let other = WindowFrame(origin: CGPoint(x: 600, y: 100), size: CGSize(width: 100, height: 100))
        let otherRect = CGRect(origin: other.origin, size: other.size)
        // Stack order is the reverse of target order; the first target's window is behind a cover.
        let stack = [
            entry(1, pid: 11, rect: otherRect),
            entry(2, pid: 30, rect: targetRect),
            entry(3, pid: 10, rect: targetRect),
        ]
        let result = regions([(10, target), (11, other)], stack)
        XCTAssertEqual(result, [.visible([]), .visible([otherRect])])
    }

    func test_visibleRegions_sameProcessWindowsWithinTolerance_eachMatchesItsClosestEntry() {
        let frameOne = WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300))
        let frameTwo = WindowFrame(origin: CGPoint(x: 101.5, y: 100), size: CGSize(width: 400, height: 300))
        let rectOne = CGRect(origin: frameOne.origin, size: frameOne.size)
        let rectTwo = CGRect(origin: frameTwo.origin, size: frameTwo.size)
        // Reversed stack order: a first-match rule would give the front entry to the first target.
        let result = regions([(1, frameOne), (1, frameTwo)], [
            entry(2, pid: 1, rect: rectTwo),
            entry(1, pid: 1, rect: rectOne),
        ])
        // Target two matches the front entry (nothing above it); target one sits behind it.
        XCTAssertEqual(result[1], .visible([rectTwo]))
        XCTAssertEqual(result[0], .visible(RectRegion.subtracting(rectTwo, from: [rectOne])))
    }
}
