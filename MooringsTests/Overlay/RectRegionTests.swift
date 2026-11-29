import CoreGraphics
import XCTest
@testable import Moorings

final class RectRegionTests: XCTestCase {
    private let base = CGRect(x: 0, y: 0, width: 100, height: 100)

    private func area(_ rects: [CGRect]) -> CGFloat {
        rects.reduce(0) { $0 + $1.width * $1.height }
    }

    private func contains(_ rects: [CGRect], _ point: CGPoint) -> Bool {
        rects.contains { $0.contains(point) }
    }

    private func assertNonOverlapping(_ rects: [CGRect], file: StaticString = #filePath, line: UInt = #line) {
        for first in rects.indices {
            for second in rects.indices where second > first {
                XCTAssertFalse(
                    rects[first].intersects(rects[second]),
                    "pieces overlap",
                    file: file,
                    line: line
                )
            }
        }
    }

    func test_subtracting_noOverlap_leavesRegionUnchanged() {
        let result = RectRegion.subtracting(CGRect(x: 200, y: 200, width: 50, height: 50), from: [base])
        XCTAssertEqual(area(result), 10000)
        XCTAssertTrue(contains(result, CGPoint(x: 50, y: 50)))
    }

    func test_subtracting_fullCover_returnsEmpty() {
        let result = RectRegion.subtracting(CGRect(x: -10, y: -10, width: 200, height: 200), from: [base])
        XCTAssertEqual(result, [])
    }

    func test_subtracting_edgeCut_removesStrip() {
        let result = RectRegion.subtracting(CGRect(x: 0, y: 0, width: 40, height: 100), from: [base])
        XCTAssertEqual(area(result), 6000)
        XCTAssertFalse(contains(result, CGPoint(x: 20, y: 50)))
        XCTAssertTrue(contains(result, CGPoint(x: 70, y: 50)))
        assertNonOverlapping(result)
    }

    func test_subtracting_cornerCut_removesCorner() {
        let result = RectRegion.subtracting(CGRect(x: 60, y: 60, width: 100, height: 100), from: [base])
        XCTAssertEqual(area(result), 10000 - 40 * 40)
        XCTAssertFalse(contains(result, CGPoint(x: 80, y: 80)))
        XCTAssertTrue(contains(result, CGPoint(x: 80, y: 30)))
        XCTAssertTrue(contains(result, CGPoint(x: 30, y: 80)))
        assertNonOverlapping(result)
    }

    func test_subtracting_centreCut_leavesHoleInFourPieces() {
        let result = RectRegion.subtracting(CGRect(x: 40, y: 40, width: 20, height: 20), from: [base])
        XCTAssertEqual(result.count, 4)
        XCTAssertEqual(area(result), 10000 - 400)
        XCTAssertFalse(contains(result, CGPoint(x: 50, y: 50)))
        let samples = [
            CGPoint(x: 10, y: 10), CGPoint(x: 90, y: 10), CGPoint(x: 10, y: 90),
            CGPoint(x: 90, y: 90), CGPoint(x: 50, y: 10), CGPoint(x: 50, y: 90),
        ]
        for point in samples {
            XCTAssertTrue(contains(result, point), "\(point)")
        }
        assertNonOverlapping(result)
    }

    func test_subtracting_multipleRects_cutsEachOne() {
        let second = CGRect(x: 200, y: 0, width: 100, height: 100)
        let cut = CGRect(x: 50, y: 0, width: 200, height: 100)
        let result = RectRegion.subtracting(cut, from: [base, second])
        // base keeps x 0..50; second keeps x 250..300.
        XCTAssertEqual(area(result), 5000 + 5000)
        XCTAssertTrue(contains(result, CGPoint(x: 25, y: 50)))
        XCTAssertTrue(contains(result, CGPoint(x: 275, y: 50)))
        XCTAssertFalse(contains(result, CGPoint(x: 75, y: 50)))
        XCTAssertFalse(contains(result, CGPoint(x: 225, y: 50)))
    }

    func test_subtracting_emptyRegion_returnsEmpty() {
        XCTAssertEqual(RectRegion.subtracting(base, from: []), [])
    }

    func test_subtracting_touchingEdgeOnly_leavesRegionUnchanged() {
        let result = RectRegion.subtracting(CGRect(x: 100, y: 0, width: 50, height: 100), from: [base])
        XCTAssertEqual(area(result), 10000)
    }
}
