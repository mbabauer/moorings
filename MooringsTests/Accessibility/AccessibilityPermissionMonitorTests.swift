import XCTest
@testable import Moorings

// MARK: - Mock Dependencies

final class MockAccessibilityPermissionMonitor {
    var isTrustedReturnValue = false
    var promptForTrustReturnValue = false
    var functionalProbeReturnValue = false
    var functionalProbeCallCount = 0

    func createMonitor() -> AccessibilityPermissionMonitor {
        AccessibilityPermissionMonitor(
            isTrusted: { self.isTrustedReturnValue },
            promptForTrust: { self.promptForTrustReturnValue },
            functionalProbe: {
                self.functionalProbeCallCount += 1
                return self.functionalProbeReturnValue
            }
        )
    }
}

// MARK: - Tests

@MainActor
final class AccessibilityPermissionMonitorTests: XCTestCase {
    var mockDeps: MockAccessibilityPermissionMonitor!

    override func setUp() {
        super.setUp()
        mockDeps = MockAccessibilityPermissionMonitor()
    }

    // MARK: - Initial State

    func test_initialStatus_isNotTrusted() {
        let monitor = mockDeps.createMonitor()
        XCTAssertEqual(monitor.status, .notTrusted)
    }

    // MARK: - resolveStatus Logic (Priority 2)

    func test_resolveStatus_returnsNotTrusted_whenIsTrustedReturnsFalse() {
        mockDeps.isTrustedReturnValue = false
        let monitor = mockDeps.createMonitor()
        let status = monitor.refreshStatus()
        XCTAssertEqual(status, .notTrusted)
    }

    func test_resolveStatus_returnsTrusted_whenIsTrustedTrueAndProbeSucceeds() {
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        let monitor = mockDeps.createMonitor()
        let status = monitor.refreshStatus()
        XCTAssertEqual(status, .trusted)
    }

    func test_resolveStatus_returnsTrustedButNotFunctional_whenIsTrustedTrueAndProbeFails() {
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = false
        let monitor = mockDeps.createMonitor()
        let status = monitor.refreshStatus()
        XCTAssertEqual(status, .trustedButNotFunctional)
    }

    // MARK: - Probe Optimization (Priority 2)

    func test_resolveStatus_skipsProbeAfterStatusIsTrusted() {
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        let monitor = mockDeps.createMonitor()

        // First refresh: probe is called
        _ = monitor.refreshStatus()
        let probeCallCountAfterFirst = mockDeps.functionalProbeCallCount
        XCTAssertGreaterThan(probeCallCountAfterFirst, 0)

        // Second refresh: probe should be skipped since status is already .trusted
        _ = monitor.refreshStatus()
        let probeCallCountAfterSecond = mockDeps.functionalProbeCallCount
        XCTAssertEqual(probeCallCountAfterFirst, probeCallCountAfterSecond)
    }

    func test_resolveStatus_alwaysChecksTrust_evenAfterTrusted() {
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        let monitor = mockDeps.createMonitor()

        // First refresh establishes .trusted
        _ = monitor.refreshStatus()
        XCTAssertEqual(monitor.status, .trusted)

        // Trust is revoked externally
        mockDeps.isTrustedReturnValue = false

        // Second refresh should detect the change
        let status = monitor.refreshStatus()
        XCTAssertEqual(status, .notTrusted)
    }

    func test_resolveStatus_callsProbeWhenStatusIsNotTrustedButTrustGranted() {
        // Start untrusted
        mockDeps.isTrustedReturnValue = false
        let monitor = mockDeps.createMonitor()
        _ = monitor.refreshStatus()
        XCTAssertEqual(monitor.status, .notTrusted)

        // Trust granted
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        mockDeps.functionalProbeCallCount = 0

        // Next refresh should call the probe
        _ = monitor.refreshStatus()
        XCTAssertGreaterThan(mockDeps.functionalProbeCallCount, 0)
    }

    // MARK: - Status Change Detection

    func test_refreshStatus_firesCallbackOnStatusChange() {
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        let monitor = mockDeps.createMonitor()

        var capturedStatus: AccessibilityPermissionStatus?
        var callCount = 0
        monitor.onStatusChanged = { status in
            callCount += 1
            capturedStatus = status
        }

        _ = monitor.refreshStatus()

        XCTAssertEqual(callCount, 1)
        XCTAssertEqual(capturedStatus, .trusted)
    }

    func test_refreshStatus_doesNotFireCallbackIfStatusUnchanged() {
        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        let monitor = mockDeps.createMonitor()

        var callCount = 0
        monitor.onStatusChanged = { _ in
            callCount += 1
        }

        _ = monitor.refreshStatus()
        _ = monitor.refreshStatus()

        // Should be called only once (first change from notTrusted to trusted)
        XCTAssertEqual(callCount, 1)
    }

    // MARK: - requestPermission

    func test_requestPermission_callsPrompt() {
        var promptCalled = false
        let monitor = AccessibilityPermissionMonitor(
            isTrusted: { self.mockDeps.isTrustedReturnValue },
            promptForTrust: {
                promptCalled = true
                return self.mockDeps.promptForTrustReturnValue
            },
            functionalProbe: { self.mockDeps.functionalProbeReturnValue }
        )

        monitor.requestPermission()
        XCTAssertTrue(promptCalled)
    }

    func test_requestPermission_refreshesStatusAfterPrompt() {
        var callbackFired = false
        let monitor = AccessibilityPermissionMonitor(
            isTrusted: { true },
            promptForTrust: { true },
            functionalProbe: { true }
        )

        monitor.onStatusChanged = { _ in
            callbackFired = true
        }

        monitor.requestPermission()
        XCTAssertTrue(callbackFired)
    }

    // MARK: - Status Property Tests

    func test_status_updatesOnRefresh() {
        mockDeps.isTrustedReturnValue = false
        let monitor = mockDeps.createMonitor()
        XCTAssertEqual(monitor.status, .notTrusted)

        mockDeps.isTrustedReturnValue = true
        mockDeps.functionalProbeReturnValue = true
        _ = monitor.refreshStatus()

        XCTAssertEqual(monitor.status, .trusted)
    }
}

// MARK: - AccessibilityPermissionStatus Tests

final class AccessibilityPermissionStatusTests: XCTestCase {
    func test_permitsAccessibilityCalls_isTrueForTrusted() {
        let status = AccessibilityPermissionStatus.trusted
        XCTAssertTrue(status.permitsAccessibilityCalls)
    }

    func test_permitsAccessibilityCalls_isFalseForNotTrusted() {
        let status = AccessibilityPermissionStatus.notTrusted
        XCTAssertFalse(status.permitsAccessibilityCalls)
    }

    func test_permitsAccessibilityCalls_isFalseForTrustedButNotFunctional() {
        let status = AccessibilityPermissionStatus.trustedButNotFunctional
        XCTAssertFalse(status.permitsAccessibilityCalls)
    }

    func test_statusEquality() {
        XCTAssertEqual(AccessibilityPermissionStatus.trusted, .trusted)
        XCTAssertEqual(AccessibilityPermissionStatus.notTrusted, .notTrusted)
        XCTAssertEqual(AccessibilityPermissionStatus.trustedButNotFunctional, .trustedButNotFunctional)
    }

    func test_statusInequality() {
        XCTAssertNotEqual(AccessibilityPermissionStatus.trusted, .notTrusted)
        XCTAssertNotEqual(AccessibilityPermissionStatus.trusted, .trustedButNotFunctional)
        XCTAssertNotEqual(AccessibilityPermissionStatus.notTrusted, .trustedButNotFunctional)
    }
}
