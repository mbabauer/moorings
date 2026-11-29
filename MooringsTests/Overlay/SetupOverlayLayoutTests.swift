import CoreGraphics
import XCTest
@testable import Moorings

final class SetupOverlayLayoutTests: XCTestCase {
    func test_frames_normalWindow_borderEqualsWindowAndBadgeInTopRight() {
        let frame = CGRect(x: 100, y: 200, width: 800, height: 600)
        let result = SetupOverlayLayout.frames(forWindowFrame: frame)
        XCTAssertEqual(result.border, frame)
        XCTAssertEqual(result.badge, CGRect(x: 862, y: 762, width: 32, height: 32))
    }

    func test_frames_smallWindow_clampsBadgeOriginToWindowMin() {
        let frame = CGRect(x: 10, y: 20, width: 30, height: 32)
        let badge = SetupOverlayLayout.frames(forWindowFrame: frame).badge
        XCTAssertEqual(badge, CGRect(x: 10, y: 20, width: 32, height: 32))
    }

    func test_frames_windowSmallerThanBadge_overflowsRightAndTopOnly() {
        let frame = CGRect(x: 50, y: 60, width: 20, height: 10)
        let badge = SetupOverlayLayout.frames(forWindowFrame: frame).badge
        XCTAssertEqual(badge.minX, 50)
        XCTAssertEqual(badge.minY, 60)
        XCTAssertEqual(badge.size, CGSize(width: 32, height: 32))
    }

    func test_frames_customInsetAndSize_usesThem() {
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let badge = SetupOverlayLayout.frames(forWindowFrame: frame, badgeSize: 20, inset: 10).badge
        XCTAssertEqual(badge, CGRect(x: 370, y: 270, width: 20, height: 20))
    }

    func test_frames_negativeOrigin_offsetsFromWindowCorner() {
        let frame = CGRect(x: -1500, y: -100, width: 500, height: 400)
        let result = SetupOverlayLayout.frames(forWindowFrame: frame)
        XCTAssertEqual(result.border, frame)
        XCTAssertEqual(result.badge, CGRect(x: -1038, y: 262, width: 32, height: 32))
    }

    func test_frames_badgeLiesInsideWindowForRegularWindow() {
        let frame = CGRect(x: 300, y: 300, width: 200, height: 150)
        let result = SetupOverlayLayout.frames(forWindowFrame: frame)
        XCTAssertTrue(frame.contains(result.badge))
    }
}
