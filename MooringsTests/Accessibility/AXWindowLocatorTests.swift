import ApplicationServices
import XCTest
@testable import Moorings

final class AXWindowLocatorTests: XCTestCase {
    func test_firstWindow_whenMonitorDoesNotPermitAX_returnsNotTrusted() {
        for status in [AccessibilityPermissionStatus.notTrusted, .trustedButNotFunctional] {
            let monitor = MockPermissionMonitor(status: status)

            // Finder is always running, so an ungated lookup would get past
            // the trust check on a machine where the host is trusted.
            let result = AXWindowLocator.firstWindow(
                forBundleIdentifier: "com.apple.finder",
                permissionMonitor: monitor
            )

            guard case let .failure(error) = result, case .notTrusted = error else {
                XCTFail("Expected .failure(.notTrusted) for \(status), got \(result)")
                continue
            }
        }
    }
}
