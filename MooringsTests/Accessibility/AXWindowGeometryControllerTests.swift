import ApplicationServices
import CoreGraphics
import XCTest
@testable import Moorings

// MARK: - Mock AXAttributeAccessing

/// Scripted accessor; the `AXUIElement` handed to it is only an opaque
/// token and is never passed to a real AX function.
final class MockAXAttributeAccessor: AXAttributeAccessing {
    enum Call: Equatable {
        case copy(String)
        case isSettable(String)
        case set(String)
    }

    var copyResults: [String: (AXError, CFTypeRef?)] = [:]
    var settableResults: [String: (AXError, Bool)] = [:]
    var setResult: AXError = .success
    private(set) var calls: [Call] = []
    private(set) var setValues: [(attribute: String, value: CFTypeRef)] = []

    func copyValue(of _: AXUIElement, attribute: CFString) -> (AXError, CFTypeRef?) {
        calls.append(.copy(attribute as String))
        return copyResults[attribute as String] ?? (.failure, nil)
    }

    func isSettable(_: AXUIElement, attribute: CFString) -> (AXError, Bool) {
        calls.append(.isSettable(attribute as String))
        return settableResults[attribute as String] ?? (.success, true)
    }

    func setValue(_ value: CFTypeRef, of _: AXUIElement, attribute: CFString) -> AXError {
        calls.append(.set(attribute as String))
        setValues.append((attribute: attribute as String, value: value))
        return setResult
    }
}

// MARK: - Tests

final class AXWindowGeometryControllerTests: XCTestCase {
    private let sizeAttribute = kAXSizeAttribute as String
    private let positionAttribute = kAXPositionAttribute as String
    private var accessor: MockAXAttributeAccessor!
    private var monitor: MockPermissionMonitor!
    /// Opaque handle only; nothing calls into it except through `accessor`.
    private let element = AXUIElementCreateApplication(99999)

    override func setUp() {
        super.setUp()
        accessor = MockAXAttributeAccessor()
        monitor = MockPermissionMonitor(status: .trusted)
    }

    private func makeController() -> AXWindowGeometryController {
        AXWindowGeometryController(element: element, permissionMonitor: monitor, attributes: accessor)
    }

    private func axValue(_ point: CGPoint) -> AXValue? {
        var copy = point
        return AXValueCreate(.cgPoint, &copy)
    }

    private func axValue(_ size: CGSize) -> AXValue? {
        var copy = size
        return AXValueCreate(.cgSize, &copy)
    }

    private func decodedSize(_ value: CFTypeRef) -> CGSize? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        // swiftlint:disable:next force_cast
        guard AXValueGetValue(value as! AXValue, .cgSize, &size) else { return nil }
        return size
    }

    private func decodedPoint(_ value: CFTypeRef) -> CGPoint? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        // swiftlint:disable:next force_cast
        guard AXValueGetValue(value as! AXValue, .cgPoint, &point) else { return nil }
        return point
    }

    // MARK: - Permission gate

    func test_readFrame_whenMonitorDoesNotPermit_returnsNilWithoutAccessorCalls() {
        for status in [AccessibilityPermissionStatus.notTrusted, .trustedButNotFunctional] {
            monitor.status = status

            XCTAssertNil(makeController().readFrame())
        }
        XCTAssertTrue(accessor.calls.isEmpty)
    }

    func test_writes_whenMonitorDoesNotPermit_returnFalseWithoutAccessorCalls() {
        monitor.status = .notTrusted
        let controller = makeController()

        XCTAssertFalse(controller.writeSize(CGSize(width: 500, height: 400)))
        XCTAssertFalse(controller.writePosition(CGPoint(x: 1, y: 2)))
        XCTAssertTrue(accessor.calls.isEmpty)
    }

    func test_permissionIsReevaluatedOnEveryCall() {
        monitor.status = .notTrusted
        let controller = makeController()
        XCTAssertFalse(controller.writeSize(CGSize(width: 1, height: 1)))

        monitor.status = .trusted

        XCTAssertTrue(controller.writeSize(CGSize(width: 1, height: 1)))
    }

    // MARK: - Settable checks

    func test_writeSize_whenNotSettable_returnsFalseAndDoesNotSet() {
        accessor.settableResults[sizeAttribute] = (.success, false)

        let result = makeController().writeSize(CGSize(width: 500, height: 400))

        XCTAssertFalse(result)
        XCTAssertEqual(accessor.calls, [.isSettable(sizeAttribute)])
    }

    func test_writePosition_whenNotSettable_returnsFalseAndDoesNotSet() {
        accessor.settableResults[positionAttribute] = (.success, false)

        let result = makeController().writePosition(CGPoint(x: 1, y: 2))

        XCTAssertFalse(result)
        XCTAssertEqual(accessor.calls, [.isSettable(positionAttribute)])
    }

    func test_writeSize_whenIsSettableErrors_returnsFalseAndDoesNotSet() {
        // The flag is documented as meaningless on error, so it is `true`
        // here to prove the error wins.
        accessor.settableResults[sizeAttribute] = (.cannotComplete, true)

        let result = makeController().writeSize(CGSize(width: 500, height: 400))

        XCTAssertFalse(result)
        XCTAssertFalse(accessor.calls.contains(.set(sizeAttribute)))
    }

    func test_writePosition_whenIsSettableErrors_returnsFalseAndDoesNotSet() {
        accessor.settableResults[positionAttribute] = (.invalidUIElement, true)

        let result = makeController().writePosition(CGPoint(x: 1, y: 2))

        XCTAssertFalse(result)
        XCTAssertFalse(accessor.calls.contains(.set(positionAttribute)))
    }

    // MARK: - Writes

    func test_writeSize_whenSettable_setsSizeAttributeWithRequestedSize() throws {
        let result = makeController().writeSize(CGSize(width: 500, height: 400))

        XCTAssertTrue(result)
        let written = try XCTUnwrap(accessor.setValues.first)
        XCTAssertEqual(accessor.setValues.count, 1)
        XCTAssertEqual(written.attribute, sizeAttribute)
        XCTAssertEqual(decodedSize(written.value), CGSize(width: 500, height: 400))
    }

    func test_writePosition_whenSettable_setsPositionAttributeWithRequestedPoint() throws {
        let result = makeController().writePosition(CGPoint(x: -120.5, y: 40))

        XCTAssertTrue(result)
        let written = try XCTUnwrap(accessor.setValues.first)
        XCTAssertEqual(accessor.setValues.count, 1)
        XCTAssertEqual(written.attribute, positionAttribute)
        XCTAssertEqual(decodedPoint(written.value), CGPoint(x: -120.5, y: 40))
    }

    func test_writeSize_whenSetValueFails_returnsFalse() {
        accessor.setResult = .cannotComplete

        XCTAssertFalse(makeController().writeSize(CGSize(width: 500, height: 400)))
    }

    func test_writePosition_whenSetValueFails_returnsFalse() {
        accessor.setResult = .attributeUnsupported

        XCTAssertFalse(makeController().writePosition(CGPoint(x: 1, y: 2)))
    }

    // MARK: - Reads

    func test_readFrame_withValidPointAndSize_returnsFrame() throws {
        accessor.copyResults[positionAttribute] = try (.success, XCTUnwrap(axValue(CGPoint(x: 10, y: 20))))
        accessor.copyResults[sizeAttribute] = try (.success, XCTUnwrap(axValue(CGSize(width: 800, height: 600))))

        let frame = makeController().readFrame()

        XCTAssertEqual(frame, WindowFrame(origin: CGPoint(x: 10, y: 20), size: CGSize(width: 800, height: 600)))
    }

    func test_readFrame_whenValueIsNotAnAXValue_returnsNil() throws {
        accessor.copyResults[positionAttribute] = (.success, "not an AXValue" as CFString)
        accessor.copyResults[sizeAttribute] = try (.success, XCTUnwrap(axValue(CGSize(width: 800, height: 600))))

        XCTAssertNil(makeController().readFrame())
    }

    func test_readFrame_whenSizeIsNotAnAXValue_returnsNil() throws {
        accessor.copyResults[positionAttribute] = try (.success, XCTUnwrap(axValue(CGPoint(x: 10, y: 20))))
        accessor.copyResults[sizeAttribute] = (.success, "800x600" as CFString)

        XCTAssertNil(makeController().readFrame())
    }

    func test_readFrame_whenCopyValueErrors_returnsNil() throws {
        accessor.copyResults[positionAttribute] = try (.cannotComplete, XCTUnwrap(axValue(CGPoint(x: 10, y: 20))))
        accessor.copyResults[sizeAttribute] = try (.success, XCTUnwrap(axValue(CGSize(width: 800, height: 600))))

        XCTAssertNil(makeController().readFrame())
    }

    func test_readFrame_whenAXValueHasWrongType_returnsNil() throws {
        // A size AXValue where a point is expected must not decode.
        accessor.copyResults[positionAttribute] = try (.success, XCTUnwrap(axValue(CGSize(width: 1, height: 2))))
        accessor.copyResults[sizeAttribute] = try (.success, XCTUnwrap(axValue(CGSize(width: 800, height: 600))))

        XCTAssertNil(makeController().readFrame())
    }
}
