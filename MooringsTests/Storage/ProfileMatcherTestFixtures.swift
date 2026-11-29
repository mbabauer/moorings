import XCTest
@testable import Moorings

class ProfileMatcherTestCase: XCTestCase {
    var matcher: ProfileMatcher!

    override func setUp() {
        super.setUp()
        matcher = ProfileMatcher()
    }
}
