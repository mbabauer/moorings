import ApplicationServices
import XCTest
@testable import Moorings

final class AXWindowPropertiesReaderTests: XCTestCase {
    private var accessor: MockAXAttributeAccessor!
    private var monitor: MockPermissionMonitor!
    private let element = AXUIElementCreateApplication(99998)

    override func setUp() {
        super.setUp()
        accessor = MockAXAttributeAccessor()
        monitor = MockPermissionMonitor(status: .trusted)
        stubStandardWindow()
    }

    private func makeReader() -> AXWindowPropertiesReader {
        AXWindowPropertiesReader(permissionMonitor: monitor, attributes: accessor)
    }

    private func stubStandardWindow() {
        var point = CGPoint(x: 12, y: 34)
        var size = CGSize(width: 640, height: 480)
        accessor.copyResults[kAXSubroleAttribute as String] = (.success, kAXStandardWindowSubrole as CFString)
        accessor.copyResults[kAXMinimizedAttribute as String] = (.success, kCFBooleanFalse)
        accessor.copyResults[kAXTitleAttribute as String] = (.success, "Title" as CFString)
        accessor.copyResults[kAXPositionAttribute as String] = (.success, AXValueCreate(.cgPoint, &point))
        accessor.copyResults[kAXSizeAttribute as String] = (.success, AXValueCreate(.cgSize, &size))
    }

    func test_properties_withAllAttributes_returnsParsedValues() {
        let result = makeReader().properties(of: element)

        XCTAssertEqual(result, WindowProperties(
            subrole: kAXStandardWindowSubrole as String,
            isMinimized: false,
            title: "Title",
            frame: WindowFrame(origin: CGPoint(x: 12, y: 34), size: CGSize(width: 640, height: 480))
        ))
    }

    func test_properties_withMinimizedTrue_returnsIsMinimized() {
        accessor.copyResults[kAXMinimizedAttribute as String] = (.success, kCFBooleanTrue)

        XCTAssertEqual(makeReader().properties(of: element)?.isMinimized, true)
    }

    func test_properties_withMissingMinimized_defaultsToFalse() {
        accessor.copyResults[kAXMinimizedAttribute as String] = (.noValue, nil)

        XCTAssertEqual(makeReader().properties(of: element)?.isMinimized, false)
    }

    func test_properties_withMissingTitle_returnsNilTitle() {
        accessor.copyResults[kAXTitleAttribute as String] = (.noValue, nil)

        let result = makeReader().properties(of: element)

        XCTAssertNotNil(result)
        XCTAssertNil(result?.title)
    }

    func test_properties_withMissingSubrole_returnsNilSubrole() {
        accessor.copyResults[kAXSubroleAttribute as String] = (.noValue, nil)

        let result = makeReader().properties(of: element)

        XCTAssertNotNil(result)
        XCTAssertNil(result?.subrole)
    }

    func test_properties_withMissingPosition_returnsNil() {
        accessor.copyResults[kAXPositionAttribute as String] = (.noValue, nil)

        XCTAssertNil(makeReader().properties(of: element))
    }

    func test_properties_withMissingSize_returnsNil() {
        accessor.copyResults[kAXSizeAttribute as String] = (.noValue, nil)

        XCTAssertNil(makeReader().properties(of: element))
    }

    func test_properties_withNonSuccessErrorOnPosition_returnsNil() {
        var point = CGPoint(x: 1, y: 2)
        accessor.copyResults[kAXPositionAttribute as String] = (.cannotComplete, AXValueCreate(.cgPoint, &point))

        XCTAssertNil(makeReader().properties(of: element))
    }

    func test_properties_withInvalidElementError_returnsNil() {
        for attribute in [kAXPositionAttribute, kAXSizeAttribute] {
            stubStandardWindow()
            accessor.copyResults[attribute as String] = (.invalidUIElement, nil)

            XCTAssertNil(makeReader().properties(of: element))
        }
    }

    func test_properties_whenMonitorDoesNotPermit_returnsNilWithoutAccessorCalls() {
        for status in [AccessibilityPermissionStatus.notTrusted, .trustedButNotFunctional] {
            monitor.status = status

            XCTAssertNil(makeReader().properties(of: element))
        }
        XCTAssertTrue(accessor.calls.isEmpty)
    }
}
