import CoreGraphics
import XCTest
@testable import Moorings

final class ColorDimmingTests: XCTestCase {
    private let accuracy: CGFloat = 0.001
    private let source = CGColor(srgbRed: 0.8, green: 0.4, blue: 0.2, alpha: 0.7)

    private func components(_ color: CGColor) -> [CGFloat] {
        let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
        return color.converted(to: srgb, intent: .defaultIntent, options: nil)?.components ?? []
    }

    private func assertComponents(_ color: CGColor, _ expected: [CGFloat], line: UInt = #line) {
        let actual = components(color)
        XCTAssertEqual(actual.count, expected.count, line: line)
        for (got, want) in zip(actual, expected) {
            XCTAssertEqual(got, want, accuracy: accuracy, line: line)
        }
    }

    func test_dimmed_halfFraction_halvesRGBComponents() {
        assertComponents(ColorDimming.dimmed(source, fraction: 0.5), [0.4, 0.2, 0.1, 0.7])
    }

    func test_dimmed_defaultFraction_isHalf() {
        assertComponents(ColorDimming.dimmed(source), [0.4, 0.2, 0.1, 0.7])
    }

    func test_dimmed_zeroFraction_leavesColorUnchanged() {
        assertComponents(ColorDimming.dimmed(source, fraction: 0), [0.8, 0.4, 0.2, 0.7])
    }

    func test_dimmed_fullFraction_givesBlack() {
        assertComponents(ColorDimming.dimmed(source, fraction: 1), [0, 0, 0, 0.7])
    }

    func test_dimmed_preservesAlpha() {
        let translucent = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.25)
        assertComponents(ColorDimming.dimmed(translucent, fraction: 0.5), [0.5, 0.5, 0.5, 0.25])
    }
}
