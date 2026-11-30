import XCTest
@testable import Moorings

/// The "Restore windows when Moorings starts" option and the Options menu item.
@MainActor
final class MenuBarViewModelOptionsTests: XCTestCase {
    private var permission: MockPermissionMonitor!
    private var restorer: FakeMenuRestorer!
    private var display: FakeDisplayChangeObserver!
    private var scheduler: ManualScheduler!
    private var restoresOnLaunch = true
    private var optionsOpenCount = 0
    /// The model captures itself weakly in its callbacks, so a test must keep it alive.
    private var startedSUT: MenuBarViewModel?

    override func setUp() {
        super.setUp()
        permission = MockPermissionMonitor(status: .trusted)
        restorer = FakeMenuRestorer()
        display = FakeDisplayChangeObserver()
        scheduler = ManualScheduler()
        restoresOnLaunch = true
        optionsOpenCount = 0
    }

    private func makeSUT() -> MenuBarViewModel {
        MenuBarViewModel(
            permissionMonitor: permission,
            setupSession: FakeSetupSession(),
            restorer: restorer,
            displayMonitor: display,
            scheduler: scheduler,
            restoresAutomatically: true,
            restoresOnLaunch: { [unowned self] in restoresOnLaunch },
            permissionPollInterval: 2,
            openAccessibilitySettings: {},
            openOptions: { [unowned self] in optionsOpenCount += 1 },
            terminate: {}
        )
    }

    private func startSUT() {
        let sut = makeSUT()
        sut.start()
        startedSUT = sut
    }

    func test_start_restoreOnLaunchOn_restoresOnce() {
        startSUT()
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
    }

    func test_start_restoreOnLaunchOff_doesNotRestore() {
        restoresOnLaunch = false
        startSUT()
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_displayChange_restoreOnLaunchOff_stillRestores() {
        restoresOnLaunch = false
        startSUT()
        let sig = DisplayConfigurationSignature(displays: [
            DisplaySignature(uuidString: "D1", vendorNumber: 1, modelNumber: 2, serialNumber: 3),
        ])
        display.onConfigurationChanged?(sig)
        XCTAssertEqual(restorer.restoredSignatures, [sig])
    }

    func test_poll_grantTransitionRestoreOnLaunchOff_doesNotRestore() {
        permission.status = .notTrusted
        restoresOnLaunch = false
        startSUT()
        permission.statusAfterRefresh = .trusted
        scheduler.advance(by: 2)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_poll_grantTransitionRestoreOnLaunchTurnedOffAfterStart_doesNotRestore() {
        permission.status = .notTrusted
        startSUT()
        restoresOnLaunch = false
        permission.statusAfterRefresh = .trusted
        scheduler.advance(by: 2)
        XCTAssertEqual(restorer.restoreNowCallCount, 0)
    }

    func test_restoreNow_restoreOnLaunchOff_stillRestores() {
        restoresOnLaunch = false
        makeSUT().restoreNow()
        XCTAssertEqual(restorer.restoreNowCallCount, 1)
    }

    func test_openOptions_opensOptionsOnce() {
        makeSUT().openOptions()
        XCTAssertEqual(optionsOpenCount, 1)
    }
}
