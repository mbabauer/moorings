import CoreGraphics
import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayControllerVisibilityTests: XCTestCase {
    private let screenHeight: CGFloat = 1000
    /// Cocoa frame: (100, 600, 400, 300); badge (462, 862, 32, 32).
    private let axFrame = WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300))

    private var border: FakeSetupBorderWindow!
    private var badge: FakeLockBadgeWindow!
    private var controller: SetupOverlayController!

    override func setUp() async throws {
        try await super.setUp()
        border = FakeSetupBorderWindow()
        badge = FakeLockBadgeWindow()
        controller = SetupOverlayController(
            windowFrame: axFrame,
            isLocked: false,
            palette: SetupOverlayTestColors.palette,
            primaryScreenHeight: { [screenHeight] in screenHeight },
            border: border,
            badge: badge
        )
    }

    func test_applyVisibleRegion_unknown_clearsMaskAndShowsBadge() {
        controller.applyVisibleRegion(.unknown)
        XCTAssertEqual(border.masks, [nil])
        XCTAssertEqual(badge.visibleStates, [true])
    }

    func test_applyVisibleRegion_emptyVisible_hidesBorderAndBadge() {
        controller.applyVisibleRegion(.visible([]))
        XCTAssertEqual(border.masks, [[]])
        XCTAssertEqual(badge.visibleStates, [false])
    }

    func test_applyVisibleRegion_fullyVisible_masksWholeWindowAndShowsBadge() {
        controller.applyVisibleRegion(.visible([CGRect(x: 100, y: 100, width: 400, height: 300)]))
        XCTAssertEqual(border.masks, [[CGRect(x: 0, y: 0, width: 400, height: 300)]])
        XCTAssertEqual(badge.visibleStates, [true])
    }

    func test_applyVisibleRegion_partiallyCovered_convertsToWindowLocalCocoa() {
        // AX visible rect (250, 100, 250, 300): the left 150pt is covered.
        // Cocoa y = 1000 - 100 - 300 = 600 -> (250, 600, 250, 300).
        // Local = minus border origin (100, 600) -> (150, 0, 250, 300).
        controller.applyVisibleRegion(.visible([CGRect(x: 250, y: 100, width: 250, height: 300)]))
        XCTAssertEqual(border.masks, [[CGRect(x: 150, y: 0, width: 250, height: 300)]])
        // Badge (462..494, 862..894) lies inside Cocoa x 250..500, y 600..900.
        XCTAssertEqual(badge.visibleStates, [true])
    }

    func test_applyVisibleRegion_topStripCovered_hidesBadge() {
        // AX visible (100, 200, 400, 200): top 100pt covered.
        // Cocoa y = 1000 - 200 - 200 = 600 -> (100, 600, 400, 200), top edge 800 < badge top 894.
        // Local -> (0, 0, 400, 200).
        controller.applyVisibleRegion(.visible([CGRect(x: 100, y: 200, width: 400, height: 200)]))
        XCTAssertEqual(border.masks, [[CGRect(x: 0, y: 0, width: 400, height: 200)]])
        XCTAssertEqual(badge.visibleStates, [false])
    }

    func test_applyVisibleRegion_badgeCornerCovered_hidesBadge() {
        // Visible everywhere except an AX square covering the badge's top-right corner:
        // AX badge top-right is around (494, 106); remove x>=490, y<=110 by giving
        // two rects (left part and the lower-right part) that leave that corner out.
        // Cocoa of (100,100,390,300) -> (100,600,390,300); of (490,110,10,290) -> (490,600,10,290).
        // Badge x 462..494, y 862..894: the corner x 490..494, y 890..894 is not in either rect.
        controller.applyVisibleRegion(.visible([
            CGRect(x: 100, y: 100, width: 390, height: 300),
            CGRect(x: 490, y: 110, width: 10, height: 290),
        ]))
        XCTAssertEqual(badge.visibleStates, [false])
    }

    func test_applyVisibleRegion_badgeSpansTwoAbuttingRects_showsBadge() {
        // Split at AX x = 470: Cocoa (100,600,370,300) and (470,600,30,300) abut; the badge
        // (462..494) straddles the seam and is still fully inside their union.
        controller.applyVisibleRegion(.visible([
            CGRect(x: 100, y: 100, width: 370, height: 300),
            CGRect(x: 470, y: 100, width: 30, height: 300),
        ]))
        XCTAssertEqual(badge.visibleStates, [true])
        XCTAssertEqual(border.masks.first??.count, 2)
    }

    func test_applyVisibleRegion_afterUpdate_usesCurrentBorderOrigin() {
        // Window moves to AX (0,0,200,100) -> Cocoa (0, 900, 200, 100).
        // AX region (0,0,100,100) -> Cocoa (0,900,100,100) -> local (0,0,100,100).
        controller.update(windowFrame: WindowFrame(origin: .zero, size: CGSize(width: 200, height: 100)))
        controller.applyVisibleRegion(.visible([CGRect(x: 0, y: 0, width: 100, height: 100)]))
        XCTAssertEqual(border.masks, [[CGRect(x: 0, y: 0, width: 100, height: 100)]])
    }

    func test_applyVisibleRegion_sameRegionTwice_appliesOnce() {
        let region = VisibleRegion.visible([CGRect(x: 100, y: 100, width: 400, height: 300)])
        controller.applyVisibleRegion(region)
        controller.applyVisibleRegion(region)
        XCTAssertEqual(border.masks.count, 1)
        XCTAssertEqual(badge.visibleStates.count, 1)
    }

    func test_applyVisibleRegion_differentRegion_appliesAgain() {
        controller.applyVisibleRegion(.unknown)
        controller.applyVisibleRegion(.visible([]))
        XCTAssertEqual(border.masks.count, 2)
    }

    func test_applyVisibleRegion_sameRegionAfterFrameChange_appliesAgain() {
        let region = VisibleRegion.visible([CGRect(x: 100, y: 100, width: 400, height: 300)])
        controller.applyVisibleRegion(region)
        controller.update(windowFrame: WindowFrame(origin: .zero, size: CGSize(width: 200, height: 100)))
        controller.applyVisibleRegion(region)
        XCTAssertEqual(border.masks.count, 2)
    }

    func test_applyVisibleRegion_sameRegionAfterUnchangedFrameUpdate_stillSkipped() {
        let region = VisibleRegion.visible([CGRect(x: 100, y: 100, width: 400, height: 300)])
        controller.applyVisibleRegion(region)
        controller.update(windowFrame: axFrame)
        controller.applyVisibleRegion(region)
        XCTAssertEqual(border.masks.count, 1)
    }

    func test_applyVisibleRegion_afterClose_isNoOp() {
        controller.close()
        controller.applyVisibleRegion(.unknown)
        controller.applyVisibleRegion(.visible([]))
        XCTAssertEqual(border.masks.count, 0)
        XCTAssertEqual(badge.visibleStates, [])
    }

    func test_init_passesStateColourToBadge() {
        XCTAssertEqual(badge.lockedColors, [SetupOverlayTestColors.amber])
    }

    func test_toggleLock_passesNewStateColourToBadge() {
        controller.toggleLock()
        controller.toggleLock()
        XCTAssertEqual(badge.lockedColors, [
            SetupOverlayTestColors.amber,
            SetupOverlayTestColors.green,
            SetupOverlayTestColors.amber,
        ])
    }
}
