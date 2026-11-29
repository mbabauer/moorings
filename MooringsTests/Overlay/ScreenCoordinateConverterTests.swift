import CoreGraphics
import XCTest
@testable import Moorings

final class ScreenCoordinateConverterTests: XCTestCase {
    // MARK: - Basic Conversion

    func test_converter_basicConversionFromAXToCocoaSpace() {
        // AX space: top-left origin, y down
        // Cocoa space: bottom-left origin, y up
        let axFrame = WindowFrame(origin: CGPoint(x: 100, y: 200), size: CGSize(width: 300, height: 400))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // y in Cocoa = screenHeight - axY - axHeight = 1080 - 200 - 400 = 480
        XCTAssertEqual(cocoaRect.origin.x, 100)
        XCTAssertEqual(cocoaRect.origin.y, 480)
        XCTAssertEqual(cocoaRect.size.width, 300)
        XCTAssertEqual(cocoaRect.size.height, 400)
    }

    func test_converter_preservesXCoordinate() {
        let axFrame = WindowFrame(origin: CGPoint(x: 500, y: 100), size: CGSize(width: 200, height: 200))
        let screenHeight: CGFloat = 1440

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, 500)
    }

    func test_converter_preservesDimensions() {
        let axFrame = WindowFrame(origin: CGPoint(x: 100, y: 200), size: CGSize(width: 800, height: 600))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.size.width, 800)
        XCTAssertEqual(cocoaRect.size.height, 600)
    }

    // MARK: - Origin Cases

    func test_converter_windowAtAXOrigin() {
        let axFrame = WindowFrame(origin: CGPoint.zero, size: CGSize(width: 100, height: 100))
        let screenHeight: CGFloat = 1000

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // y = 1000 - 0 - 100 = 900
        XCTAssertEqual(cocoaRect.origin.x, 0)
        XCTAssertEqual(cocoaRect.origin.y, 900)
    }

    func test_converter_windowAtCocoaOrigin() {
        // A window at the bottom-left in Cocoa space should have:
        // y in AX = screenHeight - cocoaY - height = screenHeight - 0 - height
        let screenHeight: CGFloat = 1000
        let expectedAXY = screenHeight - 100 // If window is 100 tall and at y=0 in Cocoa
        let axFrame = WindowFrame(origin: CGPoint(x: 0, y: expectedAXY), size: CGSize(width: 100, height: 100))

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.y, 0)
    }

    // MARK: - Edge Cases

    func test_converter_fullScreenWindow() {
        let screenHeight: CGFloat = 1080
        let screenWidth: CGFloat = 1920
        let axFrame = WindowFrame(origin: CGPoint.zero, size: CGSize(width: screenWidth, height: screenHeight))

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, 0)
        XCTAssertEqual(cocoaRect.origin.y, 0)
        XCTAssertEqual(cocoaRect.size.width, screenWidth)
        XCTAssertEqual(cocoaRect.size.height, screenHeight)
    }

    func test_converter_windowLargerThanScreen() {
        let screenHeight: CGFloat = 1080
        let axFrame = WindowFrame(
            origin: CGPoint(x: -100, y: -100),
            size: CGSize(width: 1920 + 200, height: 1080 + 200)
        )

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // y = 1080 - (-100) - 1280 = 1080 + 100 - 1280 = -100
        XCTAssertEqual(cocoaRect.origin.y, -100)
        XCTAssertEqual(cocoaRect.size.width, 1920 + 200)
        XCTAssertEqual(cocoaRect.size.height, 1080 + 200)
    }

    func test_converter_zeroSizeWindow() {
        let axFrame = WindowFrame(origin: CGPoint(x: 100, y: 200), size: CGSize.zero)
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.size.width, 0)
        XCTAssertEqual(cocoaRect.size.height, 0)
        // y = 1080 - 200 - 0 = 880
        XCTAssertEqual(cocoaRect.origin.y, 880)
    }

    func test_converter_pointWindowZeroSize() {
        let axFrame = WindowFrame(origin: CGPoint(x: 500, y: 500), size: CGSize.zero)
        let screenHeight: CGFloat = 1000

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, 500)
        XCTAssertEqual(cocoaRect.origin.y, 500)
        XCTAssertEqual(cocoaRect.size.width, 0)
        XCTAssertEqual(cocoaRect.size.height, 0)
    }

    // MARK: - Negative Coordinates (Secondary Screens)

    func test_converter_negativeXCoordinates() {
        // Windows on secondary screens to the left of primary can have negative x
        let axFrame = WindowFrame(origin: CGPoint(x: -1920, y: 200), size: CGSize(width: 400, height: 300))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, -1920)
    }

    func test_converter_negativeYCoordinates() {
        // Some monitor arrangements can produce negative y in AX space
        let axFrame = WindowFrame(origin: CGPoint(x: 100, y: -200), size: CGSize(width: 400, height: 300))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // y = 1080 - (-200) - 300 = 1080 + 200 - 300 = 980
        XCTAssertEqual(cocoaRect.origin.y, 980)
    }

    func test_converter_bothCoordinatesNegative() {
        let axFrame = WindowFrame(origin: CGPoint(x: -500, y: -300), size: CGSize(width: 400, height: 300))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, -500)
        // y = 1080 - (-300) - 300 = 1080 + 300 - 300 = 1080
        XCTAssertEqual(cocoaRect.origin.y, 1080)
    }

    // MARK: - Different Screen Heights

    func test_converter_1080pScreen() {
        let axFrame = WindowFrame(origin: CGPoint(x: 0, y: 100), size: CGSize(width: 100, height: 100))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.y, 880)
    }

    func test_converter_1440pScreen() {
        let axFrame = WindowFrame(origin: CGPoint(x: 0, y: 100), size: CGSize(width: 100, height: 100))
        let screenHeight: CGFloat = 1440

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.y, 1240)
    }

    func test_converter_smallScreen() {
        let axFrame = WindowFrame(origin: CGPoint(x: 0, y: 100), size: CGSize(width: 100, height: 100))
        let screenHeight: CGFloat = 768

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.y, 568)
    }

    func test_converter_retinaDisplay() {
        // Retina displays have logical vs physical pixels, but the conversion works in logical
        let axFrame = WindowFrame(origin: CGPoint(x: 0, y: 200), size: CGSize(width: 500, height: 400))
        let screenHeight: CGFloat = 900 // Logical height

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // y = 900 - 200 - 400 = 300
        XCTAssertEqual(cocoaRect.origin.y, 300)
    }

    // MARK: - Very Large/Small Values

    func test_converter_veryLargeCoordinates() {
        let axFrame = WindowFrame(origin: CGPoint(x: 10000, y: 5000), size: CGSize(width: 1000, height: 1000))
        let screenHeight: CGFloat = 8000

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, 10000)
        XCTAssertEqual(cocoaRect.origin.y, 2000)
    }

    func test_converter_fractionalCoordinates() {
        let axFrame = WindowFrame(origin: CGPoint(x: 100.5, y: 200.75), size: CGSize(width: 300.25, height: 400.5))
        let screenHeight: CGFloat = 1080.0

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        XCTAssertEqual(cocoaRect.origin.x, 100.5)
        // y = 1080.0 - 200.75 - 400.5 = 478.75
        XCTAssertEqual(cocoaRect.origin.y, 478.75)
        XCTAssertEqual(cocoaRect.size.width, 300.25)
        XCTAssertEqual(cocoaRect.size.height, 400.5)
    }

    // MARK: - Mathematical Properties

    func test_converter_isInvertible() {
        // Converting forward and back should give approximately the original
        let axFrame = WindowFrame(origin: CGPoint(x: 100, y: 200), size: CGSize(width: 400, height: 300))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // To invert: axY = screenHeight - cocoaY - height
        let reconstructedAXY = screenHeight - cocoaRect.origin.y - cocoaRect.size.height
        XCTAssertEqual(reconstructedAXY, axFrame.origin.y)
    }

    func test_converter_multipleWindowsOnSameScreen() {
        let screenHeight: CGFloat = 1080

        let window1 = WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300))
        let window2 = WindowFrame(origin: CGPoint(x: 600, y: 200), size: CGSize(width: 400, height: 300))
        let window3 = WindowFrame(origin: CGPoint(x: 100, y: 500), size: CGSize(width: 400, height: 300))

        let rect1 = ScreenCoordinateConverter.cocoaRect(fromAXFrame: window1, primaryScreenHeight: screenHeight)
        let rect2 = ScreenCoordinateConverter.cocoaRect(fromAXFrame: window2, primaryScreenHeight: screenHeight)
        let rect3 = ScreenCoordinateConverter.cocoaRect(fromAXFrame: window3, primaryScreenHeight: screenHeight)

        // All should have valid y coordinates
        XCTAssertGreaterThanOrEqual(rect1.origin.y, 0)
        XCTAssertGreaterThanOrEqual(rect2.origin.y, 0)
        XCTAssertGreaterThanOrEqual(rect3.origin.y, 0)

        // Y coordinates should be different (different AX y values)
        XCTAssertNotEqual(rect1.origin.y, rect2.origin.y)
        XCTAssertNotEqual(rect1.origin.y, rect3.origin.y)
    }

    func test_converter_windowAtTopOfScreen() {
        // Window at top of AX space (y=0)
        let axFrame = WindowFrame(origin: CGPoint.zero, size: CGSize(width: 1000, height: 200))
        let screenHeight: CGFloat = 1080

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // Should be at bottom of Cocoa space
        // y = 1080 - 0 - 200 = 880
        XCTAssertEqual(cocoaRect.origin.y, 880)
    }

    func test_converter_windowAtBottomOfScreen() {
        // Window at bottom of AX space (highest y value)
        let screenHeight: CGFloat = 1080
        let axFrame = WindowFrame(origin: CGPoint(x: 0, y: screenHeight - 200), size: CGSize(width: 1000, height: 200))

        let cocoaRect = ScreenCoordinateConverter.cocoaRect(fromAXFrame: axFrame, primaryScreenHeight: screenHeight)

        // Should be at top of Cocoa space
        // y = 1080 - 880 - 200 = 0
        XCTAssertEqual(cocoaRect.origin.y, 0)
    }
}
