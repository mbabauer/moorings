import CoreGraphics
import XCTest
@testable import Moorings

final class AXWindowFrameApplierTests: XCTestCase {
    func test_apply_writesSizePositionThenSizeAgain() {
        let controller = FakeGeometryController()
        let applier = AXWindowFrameApplier { _ in controller }
        let frame = WindowFrame(origin: CGPoint(x: 5, y: 6), size: CGSize(width: 7, height: 8))

        _ = applier.apply(frame, to: SetupFixtures.window())

        XCTAssertEqual(controller.writes, ["size 7.0x8.0", "position 5.0,6.0", "size 7.0x8.0"])
    }

    func test_apply_allWritesSucceed_returnsTrue() {
        let controller = FakeGeometryController()
        let applier = AXWindowFrameApplier { _ in controller }

        XCTAssertTrue(applier.apply(WindowFrame(origin: .zero, size: .zero), to: SetupFixtures.window()))
    }

    func test_apply_writeFails_returnsFalse() {
        let controller = FakeGeometryController()
        controller.succeeds = false
        let applier = AXWindowFrameApplier { _ in controller }

        XCTAssertFalse(applier.apply(WindowFrame(origin: .zero, size: .zero), to: SetupFixtures.window()))
    }
}
