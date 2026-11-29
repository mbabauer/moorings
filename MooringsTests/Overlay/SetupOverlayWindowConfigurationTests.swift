import AppKit
import XCTest
@testable import Moorings

/// The overlay constraints in AGENTS.md are the load-bearing part of these
/// windows, and the controller tests only use fakes, so pin them here.
/// Constructing a window does not show it or need a display.
@MainActor
final class SetupOverlayWindowConfigurationTests: XCTestCase {
    func test_borderWindow_meetsOverlayConstraints() {
        let window = SetupBorderWindow()
        XCTAssertTrue(window.ignoresMouseEvents)
        XCTAssertFalse(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .clear)
        XCTAssertFalse(window.hasShadow)
        XCTAssertEqual(window.level, .floating)
        XCTAssertEqual(window.collectionBehavior, [.canJoinAllSpaces, .stationary])
    }

    func test_borderWindow_setBorderColor_appliesToContentLayer() {
        let window = SetupBorderWindow()
        let color = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
        window.setBorderColor(color)
        XCTAssertEqual(window.contentView?.layer?.borderColor, color)
        XCTAssertEqual(window.contentView?.layer?.borderWidth, 4)
    }

    func test_borderWindow_setFrame_keepsMaskFrameInSync() {
        let window = SetupBorderWindow()
        window.setFrame(CGRect(x: 0, y: 0, width: 100, height: 80))
        window.setVisibleMask([CGRect(x: 0, y: 0, width: 50, height: 50)])
        window.setFrame(CGRect(x: 0, y: 0, width: 300, height: 200))
        XCTAssertEqual(window.contentView?.layer?.mask?.frame, CGRect(x: 0, y: 0, width: 300, height: 200))
    }

    func test_badgePanel_neverTakesFocusAndStaysVisibleWhileInactive() {
        let panel = LockBadgePanel()
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
        XCTAssertFalse(panel.canBecomeKey)
        XCTAssertFalse(panel.canBecomeMain)
        XCTAssertFalse(panel.hidesOnDeactivate)
        XCTAssertFalse(panel.ignoresMouseEvents)
        XCTAssertGreaterThan(panel.level.rawValue, NSWindow.Level.floating.rawValue)
        XCTAssertEqual(panel.collectionBehavior, [.canJoinAllSpaces, .stationary])
    }

    func test_badgePanel_contentViewAcceptsFirstMouse() {
        let panel = LockBadgePanel()
        XCTAssertEqual(panel.contentView?.acceptsFirstMouse(for: nil), true)
    }

    func test_badgePanel_onClick_isForwardedFromContentView() throws {
        let panel = LockBadgePanel()
        var clicks = 0
        panel.onClick = { clicks += 1 }
        let view = try XCTUnwrap(panel.contentView)
        let event = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        ))
        view.mouseDown(with: event)
        XCTAssertEqual(clicks, 1)
    }
}
