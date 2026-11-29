import XCTest
@testable import Moorings

@MainActor
final class MenuBarViewModelTests: XCTestCase {
    private var permission: MockPermissionMonitor!
    private var session: FakeSetupSession!
    private var restorer: FakeMenuRestorer!
    private var display: FakeDisplayChangeObserver!
    private var scheduler: ManualScheduler!
    private var settingsOpenCount = 0
    private var terminateCount = 0
    /// The model captures itself weakly in its callbacks, so a test must keep it alive
    /// or every callback becomes a silent no-op.
    private var startedSUT: MenuBarViewModel?

    override func setUp() {
        super.setUp()
        permission = MockPermissionMonitor(status: .trusted)
        session = FakeSetupSession()
        restorer = FakeMenuRestorer()
        display = FakeDisplayChangeObserver()
        scheduler = ManualScheduler()
        settingsOpenCount = 0
        terminateCount = 0
    }

    private func startSUT(auto: Bool = true) {
        let sut = makeSUT(auto: auto)
        sut.start()
        startedSUT = sut
    }

    private func makeSUT(auto: Bool = true) -> MenuBarViewModel {
        MenuBarViewModel(
            permissionMonitor: permission,
            setupSession: session,
            restorer: restorer,
            displayMonitor: display,
            scheduler: scheduler,
            restoresAutomatically: auto,
            permissionPollInterval: 2,
            openAccessibilitySettings: { [unowned self] in settingsOpenCount += 1 },
            terminate: { [unowned self] in terminateCount += 1 }
        )
    }

    private func signature() -> DisplayConfigurationSignature {
        DisplayConfigurationSignature(displays: [
            DisplaySignature(uuidString: "D1", vendorNumber: 1, modelNumber: 2, serialNumber: 3),
        ])
    }

    private func summary(applied: Int, failed: Int = 0) -> RestoreResult {
        .restored(RestoreSummary(applied: applied, failed: failed, skipped: []))
    }

    // MARK: init

    func test_init_hasNoSideEffects() {
        _ = makeSUT()
        XCTAssertEqual(display.startCallCount, 0)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
        XCTAssertEqual(permission.requestPermissionCallCount, 0)
        XCTAssertEqual(scheduler.pendingCount, 0)
    }

    func test_init_publishesMonitorsCurrentStatus() {
        permission.status = .trustedButNotFunctional
        XCTAssertEqual(makeSUT().accessibilityStatus, .trustedButNotFunctional)
    }

    // MARK: start

    func test_start_refreshesStatusAndPublishesIt() {
        permission.status = .notTrusted
        permission.statusAfterRefresh = .trusted
        let sut = makeSUT()
        sut.start()
        XCTAssertEqual(permission.refreshStatusCallCount, 1)
        XCTAssertEqual(sut.accessibilityStatus, .trusted)
    }

    func test_start_startsDisplayMonitorAndInstallsCallback() {
        startSUT()
        XCTAssertEqual(display.startCallCount, 1)
        XCTAssertNotNil(display.onConfigurationChanged)
    }

    func test_start_trustedAndAutomatic_restoresOnce() {
        startSUT()
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
    }

    func test_start_notTrusted_doesNotRestore() {
        permission.status = .notTrusted
        startSUT()
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_start_notAutomatic_doesNotRestore() {
        startSUT(auto: false)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_start_neverRequestsPermission() {
        permission.status = .notTrusted
        startSUT()
        XCTAssertEqual(permission.requestPermissionCallCount, 0)
    }

    func test_start_schedulesPermissionPollAtInterval() {
        startSUT()
        XCTAssertEqual(scheduler.scheduledDelays, [2])
    }

    func test_start_startsPermissionMonitor() {
        startSUT()
        XCTAssertEqual(permission.startCallCount, 1)
    }

    func test_start_calledTwice_startsOnce() {
        let sut = makeSUT()
        sut.start()
        sut.start()
        XCTAssertEqual(display.startCallCount, 1)
        XCTAssertEqual(permission.startCallCount, 1)
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
        XCTAssertEqual(scheduler.pendingCount, 1)
    }

    // MARK: display change

    func test_displayChange_automatic_restoresForSignatureOnce() {
        startSUT()
        let sig = signature()
        display.onConfigurationChanged?(sig)
        XCTAssertEqual(restorer.restoredSignatures, [sig])
    }

    func test_displayChange_notAutomatic_doesNotRestore() {
        startSUT(auto: false)
        display.onConfigurationChanged?(signature())
        XCTAssertTrue(restorer.restoredSignatures.isEmpty)
    }

    func test_displayChange_notTrusted_publishesStatusAndDoesNotRestore() {
        let sut = makeSUT()
        sut.start()
        startedSUT = sut
        permission.statusAfterRefresh = .notTrusted
        display.onConfigurationChanged?(signature())
        XCTAssertTrue(restorer.restoredSignatures.isEmpty)
        XCTAssertEqual(sut.accessibilityStatus, .notTrusted)
    }

    // MARK: poll

    func test_poll_refreshesStatusAndSchedulesNextTick() {
        startSUT()
        let refreshesBefore = permission.refreshStatusCallCount
        scheduler.advance(by: 2)
        XCTAssertEqual(permission.refreshStatusCallCount, refreshesBefore + 1)
        XCTAssertEqual(scheduler.pendingCount, 1)
    }

    func test_poll_publishesStatusChange() {
        permission.status = .trusted
        let sut = makeSUT()
        sut.start()
        permission.statusAfterRefresh = .notTrusted
        scheduler.advance(by: 2)
        XCTAssertEqual(sut.accessibilityStatus, .notTrusted)
    }

    func test_poll_grantTransitionAutomatic_restoresOnceAndReportsSummary() {
        permission.status = .notTrusted
        let sut = makeSUT()
        sut.start()
        restorer.result = summary(applied: 2)
        permission.statusAfterRefresh = .trusted
        scheduler.advance(by: 2)
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
        XCTAssertEqual(sut.statusMessage, "Restored 2 windows.")
    }

    func test_poll_statusUnchanged_doesNotRestore() {
        permission.status = .notTrusted
        startSUT()
        scheduler.advance(by: 6)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_poll_grantTransitionNotAutomatic_doesNotRestore() {
        permission.status = .notTrusted
        startSUT(auto: false)
        permission.statusAfterRefresh = .trusted
        scheduler.advance(by: 2)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    // MARK: requestAccessibility / quit / status text

    func test_requestAccessibility_requestsPermissionAndOpensSettingsOnce() {
        makeSUT().requestAccessibility()
        XCTAssertEqual(permission.requestPermissionCallCount, 1)
        XCTAssertEqual(settingsOpenCount, 1)
    }

    func test_quit_terminatesOnce() {
        makeSUT().quit()
        XCTAssertEqual(terminateCount, 1)
    }

    func test_accessibilityStatusText_notTrusted_isNeededText() {
        permission.status = .notTrusted
        XCTAssertEqual(makeSUT().accessibilityStatusText, "Accessibility access needed")
    }

    func test_accessibilityStatusText_notFunctional_isRegrantText() {
        permission.status = .trustedButNotFunctional
        XCTAssertEqual(makeSUT().accessibilityStatusText, "Accessibility isn't responding. Try re-granting access.")
    }

    func test_accessibilityStatusText_trusted_isNil() {
        XCTAssertNil(makeSUT().accessibilityStatusText)
    }

    func test_canUseAccessibility_followsStatus() {
        permission.status = .trustedButNotFunctional
        XCTAssertFalse(makeSUT().canUseAccessibility)
    }

    // MARK: restoreNow

    func test_restoreNow_notPermitted_showsNeededMessageAndSkipsRestorer() {
        permission.status = .notTrusted
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, MenuBarText.accessibilityNeeded)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_restoreNow_refreshesStatusFirst() {
        permission.status = .notTrusted
        permission.statusAfterRefresh = .trusted
        makeSUT().restoreNow()
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
    }

    func test_restoreNow_appliedTwo_pluralMessage() {
        restorer.result = summary(applied: 2)
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "Restored 2 windows.")
    }

    func test_restoreNow_appliedOne_singularMessage() {
        restorer.result = summary(applied: 1)
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "Restored 1 window.")
    }

    func test_restoreNow_withFailures_appendsFailureCount() {
        restorer.result = summary(applied: 2, failed: 1)
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "Restored 2 windows. 1 couldn't be moved.")
    }

    func test_restoreNow_nothingAppliedOrFailed_saysAlreadyInPlace() {
        restorer.result = summary(applied: 0)
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "Windows are already in place.")
    }

    func test_restoreNow_noProfile_message() {
        restorer.result = .noProfile
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "No saved layout for these displays.")
    }

    func test_restoreNow_ambiguous_message() {
        restorer.result = .ambiguous(count: 2)
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "More than one saved layout matches these displays.")
    }

    func test_restoreNow_setupActive_message() {
        restorer.result = .setupActive
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, "Exit setup mode first.")
    }

    func test_restoreNow_disabled_messageIsNil() {
        restorer.result = .disabled
        let sut = makeSUT()
        sut.restoreNow()
        XCTAssertNil(sut.statusMessage)
    }

    // MARK: review follow-ups

    func test_poll_statusChange_clearsStaleMessage() {
        permission.status = .notTrusted
        let sut = makeSUT(auto: false)
        sut.start()
        sut.restoreNow()
        XCTAssertEqual(sut.statusMessage, MenuBarText.accessibilityNeeded)
        permission.statusAfterRefresh = .trusted
        scheduler.advance(by: 2)
        XCTAssertNil(sut.statusMessage)
    }

    /// Each refresh in this state runs a synchronous AX probe of Finder, so polling
    /// every couple of seconds could repeatedly stall the main thread.
    func test_poll_trustedButNotFunctional_backsOff() {
        permission.status = .notTrusted
        startSUT()
        permission.statusAfterRefresh = .trustedButNotFunctional
        scheduler.advance(by: 2)
        let refreshes = permission.refreshStatusCallCount
        scheduler.advance(by: 2)
        XCTAssertEqual(permission.refreshStatusCallCount, refreshes)
        scheduler.advance(by: MenuBarViewModel.unresponsivePollInterval)
        XCTAssertEqual(permission.refreshStatusCallCount, refreshes + 1)
    }
}
