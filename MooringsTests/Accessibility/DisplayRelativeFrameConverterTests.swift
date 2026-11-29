import CoreGraphics
import XCTest
@testable import Moorings

final class DisplayRelativeFrameConverterTests: XCTestCase {
    // MARK: - Helper Methods

    func descriptor(uuid: String, bounds: CGRect) -> DisplayBoundsDescriptor {
        DisplayBoundsDescriptor(uuidString: uuid, bounds: bounds)
    }

    func frame(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> WindowFrame {
        WindowFrame(origin: CGPoint(x: x, y: y), size: CGSize(width: width, height: height))
    }

    func relativeFrame(
        uuid: String,
        offsetX: CGFloat,
        offsetY: CGFloat,
        width: CGFloat,
        height: CGFloat
    ) -> DisplayRelativeFrame {
        DisplayRelativeFrame(
            displayUUID: uuid,
            offsetFromDisplayOrigin: CGPoint(x: offsetX, y: offsetY),
            size: CGSize(width: width, height: height)
        )
    }

    // MARK: - Empty Displays Tests

    func test_relativeFrame_returnsNil_whenDisplaysEmpty() {
        let window = frame(x: 100, y: 100, width: 400, height: 300)
        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: [])
        XCTAssertNil(result)
    }

    func test_absoluteFrame_returnsNil_whenDisplaysEmpty() {
        let relative = relativeFrame(uuid: "UUID-1", offsetX: 100, offsetY: 100, width: 400, height: 300)
        let result = DisplayRelativeFrameConverter.absoluteFrame(for: relative, displays: [])
        XCTAssertNil(result)
    }

    // MARK: - Single Display Tests

    func test_relativeFrame_withWindowFullyOnSingleDisplay() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
        let window = frame(x: 100, y: 100, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-1")
        XCTAssertEqual(result?.offsetFromDisplayOrigin.x, 100)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.y, 100)
        XCTAssertEqual(result?.size.width, 400)
        XCTAssertEqual(result?.size.height, 300)
    }

    func test_absoluteFrame_roundTripWithSingleDisplay() throws {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
        let original = frame(x: 100, y: 200, width: 500, height: 400)

        let relative = DisplayRelativeFrameConverter.relativeFrame(for: original, displays: displays)
        XCTAssertNotNil(relative)

        let absolute = try DisplayRelativeFrameConverter.absoluteFrame(for: XCTUnwrap(relative), displays: displays)
        XCTAssertNotNil(absolute)
        XCTAssertEqual(absolute?.origin.x, original.origin.x)
        XCTAssertEqual(absolute?.origin.y, original.origin.y)
        XCTAssertEqual(absolute?.size.width, original.size.width)
        XCTAssertEqual(absolute?.size.height, original.size.height)
    }

    // MARK: - Multiple Display Tests

    func test_relativeFrame_picksDisplayWithLargestOverlap() {
        // Two displays: primary and secondary
        let primary = descriptor(uuid: "UUID-PRIMARY", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let secondary = descriptor(uuid: "UUID-SECONDARY", bounds: CGRect(x: 1920, y: 0, width: 1920, height: 1080))
        let displays = [primary, secondary]

        // Window mostly on primary, slightly overlapping secondary
        // Window at x: 1400-1700, which overlaps primary much more than secondary
        let window = frame(x: 1400, y: 100, width: 300, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-PRIMARY")
    }

    func test_relativeFrame_picksSecondDisplayWhenMoreOverlap() {
        let primary = descriptor(uuid: "UUID-PRIMARY", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let secondary = descriptor(uuid: "UUID-SECONDARY", bounds: CGRect(x: 1920, y: 0, width: 1920, height: 1080))
        let displays = [primary, secondary]

        // Window mostly on secondary
        let window = frame(x: 2000, y: 100, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-SECONDARY")
    }

    // MARK: - Off-Screen Window Tests

    func test_relativeFrame_fallsBackToNearestDisplayWhenOffScreen() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]

        // Window completely off-screen to the right
        let window = frame(x: 3000, y: 500, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-1")
    }

    func test_relativeFrame_pickNearestByCenterDistance() {
        let display1 = descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let display2 = descriptor(uuid: "UUID-2", bounds: CGRect(x: 3000, y: 0, width: 1920, height: 1080))
        let displays = [display1, display2]

        // Window center is closer to display1
        let window = frame(x: 1500, y: 500, width: 100, height: 100)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-1")
    }

    // MARK: - Negative Coordinate Tests (Secondary Monitors)

    func test_relativeFrame_withNegativeCoordinates() {
        // Primary display at (0, 0), secondary to the left at (-1920, 0)
        let secondary = descriptor(uuid: "UUID-SECONDARY", bounds: CGRect(x: -1920, y: 0, width: 1920, height: 1080))
        let displays = [secondary]

        let window = frame(x: -1800, y: 100, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-SECONDARY")
        // Offset from -1920 origin
        XCTAssertEqual(result?.offsetFromDisplayOrigin.x, 120)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.y, 100)
    }

    func test_absoluteFrame_withNegativeDisplayBounds() {
        let secondary = descriptor(uuid: "UUID-SECONDARY", bounds: CGRect(x: -1920, y: 0, width: 1920, height: 1080))
        let displays = [secondary]

        let relative = relativeFrame(uuid: "UUID-SECONDARY", offsetX: 100, offsetY: 200, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.absoluteFrame(for: relative, displays: displays)

        XCTAssertNotNil(result)
        // Absolute position = display origin + offset
        XCTAssertEqual(result?.origin.x, -1820)
        XCTAssertEqual(result?.origin.y, 200)
    }

    // MARK: - Zero Size Window Tests

    func test_relativeFrame_withZeroSizeWindow() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
        let window = frame(x: 100, y: 100, width: 0, height: 0)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.size.width, 0)
        XCTAssertEqual(result?.size.height, 0)
    }

    // MARK: - Stale Display UUID Tests

    func test_absoluteFrame_returnsNil_whenDisplayUUIDNotInList() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]

        // Reference to a display that's no longer connected
        let relative = relativeFrame(uuid: "UUID-DISCONNECTED", offsetX: 100, offsetY: 100, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.absoluteFrame(for: relative, displays: displays)

        XCTAssertNil(result)
    }

    // MARK: - Three Display Arrangement Tests

    func test_relativeFrame_withThreeDisplays_picksCorrectOwner() {
        let display1 = descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let display2 = descriptor(uuid: "UUID-2", bounds: CGRect(x: 1920, y: 0, width: 1920, height: 1080))
        let display3 = descriptor(uuid: "UUID-3", bounds: CGRect(x: 3840, y: 0, width: 1920, height: 1080))
        let displays = [display1, display2, display3]

        // Window on display 2
        let window = frame(x: 2100, y: 200, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-2")
    }

    // MARK: - Offset Calculation Tests

    func test_relativeFrame_offsetCalculation_matchesExpected() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 500, y: 300, width: 1920, height: 1080))]
        let window = frame(x: 700, y: 500, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        // Offset should be (700 - 500, 500 - 300) = (200, 200)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.x, 200)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.y, 200)
    }

    func test_absoluteFrame_calculatesCorrectPosition() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 500, y: 300, width: 1920, height: 1080))]
        let relative = relativeFrame(uuid: "UUID-1", offsetX: 200, offsetY: 200, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.absoluteFrame(for: relative, displays: displays)

        XCTAssertNotNil(result)
        // Absolute position should be (500 + 200, 300 + 200) = (700, 500)
        XCTAssertEqual(result?.origin.x, 700)
        XCTAssertEqual(result?.origin.y, 500)
    }

    // MARK: - Vertical Arrangement Tests

    func test_relativeFrame_withVerticallyStackedDisplays() {
        let primary = descriptor(uuid: "UUID-PRIMARY", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let secondary = descriptor(uuid: "UUID-SECONDARY", bounds: CGRect(x: 0, y: 1080, width: 1920, height: 1080))
        let displays = [primary, secondary]

        // Window on secondary (bottom display)
        let window = frame(x: 100, y: 1200, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-SECONDARY")
    }

    // MARK: - Fractional Coordinate Tests

    func test_relativeFrame_preservesFractionalCoordinates() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
        let window = frame(x: 100.5, y: 200.75, width: 400.25, height: 300.125)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        guard let result else { return }
        XCTAssertEqual(result.offsetFromDisplayOrigin.x, 100.5, accuracy: 0.001)
        XCTAssertEqual(result.offsetFromDisplayOrigin.y, 200.75, accuracy: 0.001)
        XCTAssertEqual(result.size.width, 400.25, accuracy: 0.001)
        XCTAssertEqual(result.size.height, 300.125, accuracy: 0.001)
    }

    func test_absoluteFrame_preservesFractionalCoordinates() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
        let relative = relativeFrame(uuid: "UUID-1", offsetX: 100.5, offsetY: 200.75, width: 400.25, height: 300.125)

        let result = DisplayRelativeFrameConverter.absoluteFrame(for: relative, displays: displays)

        XCTAssertNotNil(result)
        guard let result else { return }
        XCTAssertEqual(result.origin.x, 100.5, accuracy: 0.001)
        XCTAssertEqual(result.origin.y, 200.75, accuracy: 0.001)
        XCTAssertEqual(result.size.width, 400.25, accuracy: 0.001)
        XCTAssertEqual(result.size.height, 300.125, accuracy: 0.001)
    }

    // MARK: - Retina Display Tests (Large Coordinates)

    func test_relativeFrame_withRetinaMacResolution() {
        // Retina Mac 27" 5K display has 5120x2880 native resolution
        let displays = [descriptor(uuid: "UUID-5K", bounds: CGRect(x: 0, y: 0, width: 5120, height: 2880))]
        let window = frame(x: 1000, y: 500, width: 800, height: 600)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.displayUUID, "UUID-5K")
    }

    // MARK: - Edge Cases

    func test_relativeFrame_windowAtDisplayOrigin() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 100, y: 200, width: 1920, height: 1080))]
        let window = frame(x: 100, y: 200, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.x, 0)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.y, 0)
    }

    func test_relativeFrame_windowAtDisplayBottom() {
        let displays = [descriptor(uuid: "UUID-1", bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080))]
        // Window positioned at bottom-right of display
        let window = frame(x: 1520, y: 780, width: 400, height: 300)

        let result = DisplayRelativeFrameConverter.relativeFrame(for: window, displays: displays)

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.x, 1520)
        XCTAssertEqual(result?.offsetFromDisplayOrigin.y, 780)
    }
}
