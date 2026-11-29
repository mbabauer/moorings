import ApplicationServices
import XCTest
@testable import Moorings

final class AXWindowTitleReaderTests: XCTestCase {
    func test_title_whenMonitorDoesNotPermitAX_returnsNil() {
        // Opaque handle for this process: an ungated read would succeed on a
        // machine where the test host is trusted, so nil proves the gate.
        let window = AXUIElementCreateApplication(getpid())

        for status in [AccessibilityPermissionStatus.notTrusted, .trustedButNotFunctional] {
            let reader = AXWindowTitleReader(permissionMonitor: MockPermissionMonitor(status: status))

            XCTAssertNil(reader.title(for: window), "status \(status)")
        }
    }
}
