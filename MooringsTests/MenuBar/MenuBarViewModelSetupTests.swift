import XCTest
@testable import Moorings

@MainActor
final class MenuBarViewModelSetupTests: XCTestCase {
    private var permission: MockPermissionMonitor!
    private var session: FakeSetupSession!
    private var restorer: FakeMenuRestorer!

    override func setUp() {
        super.setUp()
        permission = MockPermissionMonitor(status: .trusted)
        session = FakeSetupSession()
        restorer = FakeMenuRestorer()
    }

    private func makeSUT() -> MenuBarViewModel {
        MenuBarViewModel(
            permissionMonitor: permission,
            setupSession: session,
            restorer: restorer,
            displayMonitor: FakeDisplayChangeObserver(),
            scheduler: ManualScheduler(),
            restoresAutomatically: true,
            openAccessibilitySettings: {},
            terminate: {}
        )
    }

    func test_toggleSetup_notPermitted_showsNeededMessageAndDoesNotEnter() {
        permission.status = .notTrusted
        let sut = makeSUT()
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, MenuBarText.accessibilityNeeded)
        XCTAssertEqual(session.enterCallCount, 0)
        XCTAssertFalse(sut.isSetupActive)
    }

    func test_toggleSetup_inactive_refreshesStatusFirst() {
        permission.status = .notTrusted
        permission.statusAfterRefresh = .trusted
        let sut = makeSUT()
        sut.toggleSetup()
        XCTAssertEqual(session.enterCallCount, 1)
        XCTAssertGreaterThanOrEqual(permission.refreshStatusCallCount, 1)
    }

    /// Setup opens on the saved layout, so a locked window moved since saving
    /// snaps back instead of having its drifted frame re-saved on exit.
    func test_toggleSetup_entering_restoresBeforeSessionEnters() {
        var enterCountAtRestore: Int?
        restorer.onRestoreNow = { [unowned self] in enterCountAtRestore = session.enterCallCount }
        makeSUT().toggleSetup()
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
        XCTAssertEqual(enterCountAtRestore, 0)
        XCTAssertEqual(session.enterCallCount, 1)
    }

    func test_toggleSetup_enteringNotPermitted_doesNotRestore() {
        permission.status = .notTrusted
        makeSUT().toggleSetup()
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_toggleSetup_exiting_doesNotRestore() {
        let sut = activeSUT()
        sut.toggleSetup()
        // The single call is the one made on entering.
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
    }

    func test_toggleSetup_enteringAfterRestore_keepsSetupMessage() {
        restorer.result = .restored(RestoreSummary(applied: 2, failed: 0, skipped: []))
        session.enterResult = .noWindows
        let sut = makeSUT()
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "No windows found to set up.")
    }

    func test_toggleSetup_started_activatesWithNoMessage() {
        let sut = makeSUT()
        sut.toggleSetup()
        XCTAssertTrue(sut.isSetupActive)
        XCTAssertNil(sut.statusMessage)
        XCTAssertEqual(sut.setupButtonTitle, "Exit Setup Mode (Save)")
    }

    func test_toggleSetup_noWindows_message() {
        session.enterResult = .noWindows
        let sut = makeSUT()
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "No windows found to set up.")
        XCTAssertFalse(sut.isSetupActive)
        XCTAssertEqual(sut.setupButtonTitle, "Enter Setup Mode")
    }

    func test_toggleSetup_alreadyActiveResult_messageIsNil() {
        session.enterResult = .alreadyActive
        let sut = makeSUT()
        sut.toggleSetup()
        XCTAssertNil(sut.statusMessage)
    }

    private func activeSUT() -> MenuBarViewModel {
        let sut = makeSUT()
        sut.toggleSetup()
        return sut
    }

    func test_toggleSetup_active_exitsEvenWhenPermissionRevoked() {
        let sut = activeSUT()
        permission.status = .notTrusted
        permission.statusAfterRefresh = .notTrusted
        sut.toggleSetup()
        XCTAssertEqual(session.exitCallCount, 1)
        XCTAssertFalse(sut.isSetupActive)
    }

    func test_toggleSetup_exitSavedOne_singularMessage() {
        let sut = activeSUT()
        session.exitResult = .saved(lockedCount: 1)
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "Saved 1 locked window.")
    }

    func test_toggleSetup_exitSavedThree_pluralMessage() {
        let sut = activeSUT()
        session.exitResult = .saved(lockedCount: 3)
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "Saved 3 locked windows.")
    }

    func test_toggleSetup_exitUnchanged_message() {
        let sut = activeSUT()
        session.exitResult = .unchanged
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "No changes to save.")
    }

    func test_toggleSetup_exitNoDisplays_displaysChangedMessage() {
        let sut = activeSUT()
        session.exitResult = .noDisplays
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "Displays changed during setup, so nothing was saved.")
    }

    func test_toggleSetup_exitDisplaysChanged_displaysChangedMessage() {
        let sut = activeSUT()
        session.exitResult = .displaysChanged
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "Displays changed during setup, so nothing was saved.")
    }

    func test_toggleSetup_exitSaveFailed_message() {
        let sut = activeSUT()
        session.exitResult = .saveFailed
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "Couldn't save the layout.")
    }

    func test_toggleSetup_exitLoadFailed_message() {
        let sut = activeSUT()
        session.exitResult = .loadFailed
        sut.toggleSetup()
        XCTAssertEqual(sut.statusMessage, "Couldn't read the saved layouts, so nothing was saved.")
    }

    func test_toggleSetup_exitNotActive_messageIsNil() {
        let sut = activeSUT()
        session.exitResult = .notActive
        sut.toggleSetup()
        XCTAssertNil(sut.statusMessage)
    }
}
