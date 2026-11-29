import Foundation
@testable import Moorings

/// Scripted `AccessibilityPermissionMonitoring` for tests that must not
/// touch TCC. `refreshStatus()` adopts `statusAfterRefresh` when set.
final class MockPermissionMonitor: AccessibilityPermissionMonitoring {
    var status: AccessibilityPermissionStatus
    var statusAfterRefresh: AccessibilityPermissionStatus?
    private(set) var refreshStatusCallCount = 0
    private(set) var requestPermissionCallCount = 0
    private(set) var startCallCount = 0

    init(status: AccessibilityPermissionStatus) {
        self.status = status
    }

    func start() {
        startCallCount += 1
    }

    @discardableResult
    func refreshStatus() -> AccessibilityPermissionStatus {
        refreshStatusCallCount += 1
        if let statusAfterRefresh {
            status = statusAfterRefresh
        }
        return status
    }

    func requestPermission() {
        requestPermissionCallCount += 1
    }
}
