import CoreGraphics
import XCTest
@testable import Moorings

// MARK: - Mock WindowGeometryControlling

enum RecordedGeometryWrite: Equatable {
    case size(CGSize)
    case position(CGPoint)
}

/// Mock conforming to `WindowGeometryControlling` for testing the sequencer
/// without touching real AX APIs. Replays a scripted list of frame reads
/// (repeating the last one when exhausted, so tests do not depend on the
/// exact number of reads) and records every write with its value.
final class MockWindowGeometryController: WindowGeometryControlling {
    let frameSequence: [WindowFrame?]
    var frameIndex = 0
    var writes: [RecordedGeometryWrite] = []
    var writeResult = true
    /// Zero-based indices into `writes` that report failure regardless of `writeResult`.
    var failingWriteIndices: Set<Int> = []

    init(frameSequence: [WindowFrame?]) {
        self.frameSequence = frameSequence
    }

    func readFrame() -> WindowFrame? {
        guard !frameSequence.isEmpty else { return nil }
        let frame = frameSequence[min(frameIndex, frameSequence.count - 1)]
        frameIndex += 1
        return frame
    }

    @discardableResult
    func writeSize(_ size: CGSize) -> Bool {
        writes.append(.size(size))
        return writeResult && !failingWriteIndices.contains(writes.count - 1)
    }

    @discardableResult
    func writePosition(_ origin: CGPoint) -> Bool {
        writes.append(.position(origin))
        return writeResult && !failingWriteIndices.contains(writes.count - 1)
    }
}

// MARK: - Tests

final class WindowGeometrySequencerTests: XCTestCase {
    private let before = WindowFrame(origin: CGPoint(x: 100, y: 200), size: CGSize(width: 400, height: 300))
    private let target = WindowFrame(origin: CGPoint(x: 150, y: 250), size: CGSize(width: 500, height: 400))

    private var afterSize: WindowFrame {
        WindowFrame(origin: before.origin, size: target.size)
    }

    func test_apply_readsInitialFrameBeforeAnyWrites() {
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, target, target])

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(report.beforeFrame, before)
    }

    func test_apply_writesSizePositionSizeWithTargetValues() {
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, target, target])

        _ = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(controller.writes, [.size(target.size), .position(target.origin), .size(target.size)])
    }

    func test_apply_sizePreservedAfterPositionWrite_stillReassertsSize() {
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, target, target])

        _ = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(controller.writes.last, .size(target.size))
        XCTAssertEqual(controller.writes.count, 3)
    }

    func test_apply_sizeDriftsAfterPositionWrite_reassertsSize() {
        let drifted = WindowFrame(origin: target.origin, size: CGSize(width: 480, height: 380))
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, drifted, target])

        _ = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(controller.writes, [.size(target.size), .position(target.origin), .size(target.size)])
    }

    func test_apply_capturesFrameAfterSizeWrite() {
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, target, target])

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(report.afterSizeFrame, afterSize)
    }

    func test_apply_capturesFrameAfterPositionWrite() {
        let drifted = WindowFrame(origin: target.origin, size: CGSize(width: 490, height: 390))
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, drifted, target])

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(report.afterPositionFrame, drifted)
    }

    func test_apply_capturesFinalFrameAfterReassert() {
        let drifted = WindowFrame(origin: target.origin, size: CGSize(width: 480, height: 380))
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, drifted, target])

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertEqual(report.finalFrame, target)
        XCTAssertNotEqual(report.finalFrame, drifted)
    }

    func test_apply_unreadableFrames_stillPerformsAllThreeWritesAndReportsNilFrames() {
        let controller = MockWindowGeometryController(frameSequence: [nil])

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertNil(report.beforeFrame)
        XCTAssertNil(report.afterSizeFrame)
        XCTAssertNil(report.afterPositionFrame)
        XCTAssertNil(report.finalFrame)
        XCTAssertEqual(controller.writes, [.size(target.size), .position(target.origin), .size(target.size)])
    }

    func test_apply_negativeOrigin_passesCoordinatesThroughUnchanged() {
        let negativeTarget = WindowFrame(origin: CGPoint(x: -1200, y: -50), size: CGSize(width: 400, height: 300))
        let controller = MockWindowGeometryController(frameSequence: [before, negativeTarget])

        _ = WindowGeometrySequencer.apply(negativeTarget, using: controller)

        XCTAssertEqual(
            controller.writes,
            [.size(negativeTarget.size), .position(negativeTarget.origin), .size(negativeTarget.size)]
        )
    }

    // MARK: - allWritesSucceeded

    func test_apply_allWritesSucceed_reportsAllWritesSucceeded() {
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, target, target])

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertTrue(report.allWritesSucceeded)
    }

    func test_apply_sizeWriteFails_reportsNotAllWritesSucceeded() {
        assertNotAllSucceeded(failingWriteIndex: 0)
    }

    func test_apply_positionWriteFails_reportsNotAllWritesSucceeded() {
        assertNotAllSucceeded(failingWriteIndex: 1)
    }

    func test_apply_reassertSizeWriteFails_reportsNotAllWritesSucceeded() {
        assertNotAllSucceeded(failingWriteIndex: 2)
    }

    private func assertNotAllSucceeded(failingWriteIndex: Int, file: StaticString = #filePath, line: UInt = #line) {
        let controller = MockWindowGeometryController(frameSequence: [before, afterSize, target, target])
        controller.failingWriteIndices = [failingWriteIndex]

        let report = WindowGeometrySequencer.apply(target, using: controller)

        XCTAssertFalse(report.allWritesSucceeded, file: file, line: line)
        XCTAssertEqual(controller.writes.count, 3, "All three writes still attempted", file: file, line: line)
    }
}
