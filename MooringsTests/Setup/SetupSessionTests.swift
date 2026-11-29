import XCTest
@testable import Moorings

@MainActor
final class SetupSessionTests: XCTestCase {
    private typealias Fix = SetupFixtures

    private var store: FakeProfileStore!
    private var reader: MockDisplayConfigurationReader!
    private var manager: FakeSetupOverlayManager!
    private var windows: [VisibleWindow] = []
    private var displays: [DisplayBoundsDescriptor] = []

    override func setUp() {
        super.setUp()
        store = FakeProfileStore()
        reader = MockDisplayConfigurationReader()
        reader.signaturesToReturn = [Fix.displaySignature("D1")]
        manager = FakeSetupOverlayManager()
        windows = [Fix.window("com.a", pid: 100), Fix.window("com.b", pid: 101)]
        displays = [Fix.display1]
    }

    private func makeSession(store customStore: ProfileStoring? = nil) -> SetupSession {
        SetupSession(
            store: customStore ?? store,
            displayReader: reader,
            boundsProvider: StubBoundsProvider(descriptors: displays),
            enumerator: StubWindowEnumerator(windows: windows),
            overlayManager: manager
        )
    }

    // MARK: enter

    func test_enter_noVisibleWindows_returnsNoWindowsAndDoesNotStart() {
        windows = []
        let session = makeSession()
        XCTAssertEqual(session.enter(), .noWindows)
        XCTAssertFalse(manager.calls.contains("start"))
        XCTAssertFalse(session.isActive)
    }

    func test_enter_withWindows_startsManagerAndReturnsStarted() {
        let session = makeSession()
        XCTAssertEqual(session.enter(), .started(windowCount: 2))
        XCTAssertEqual(manager.startedWindows, windows)
        XCTAssertTrue(session.isActive)
    }

    func test_enter_profileForCurrentSignature_premarksGovernedWindowsOnly() {
        let profile = DisplayConfigProfile(
            name: "P",
            signature: Fix.signature(["D1"]),
            windowRules: [Fix.rule("com.a")]
        )
        store.profiles = [profile]
        _ = makeSession().enter()
        XCTAssertEqual(manager.initialLocks, [true, false])
    }

    func test_enter_onlyOtherConfigurationProfile_premarksNothing() {
        let profile = DisplayConfigProfile(
            name: "P",
            signature: Fix.signature(["D1", "D2"]),
            windowRules: [Fix.rule("com.a")]
        )
        store.profiles = [profile]
        _ = makeSession().enter()
        XCTAssertEqual(manager.initialLocks, [false, false])
    }

    func test_enter_whileActive_returnsAlreadyActiveWithoutRestarting() {
        let session = makeSession()
        _ = session.enter()
        XCTAssertEqual(session.enter(), .alreadyActive)
        XCTAssertEqual(manager.calls.filter { $0 == "start" }.count, 1)
    }

    // MARK: exit

    func test_exit_notActive_returnsNotActive() {
        XCTAssertEqual(makeSession().exit(), .notActive)
        XCTAssertTrue(manager.calls.isEmpty)
    }

    func test_exit_lockedWindow_savesProfileStopsManagerAndReturnsSaved() throws {
        let session = makeSession()
        _ = session.enter()
        manager.states = [
            TrackedWindowState(window: windows[0], isLocked: true),
            TrackedWindowState(window: windows[1], isLocked: false),
        ]
        XCTAssertEqual(session.exit(), .saved(lockedCount: 1))
        XCTAssertFalse(session.isActive)
        XCTAssertEqual(store.saved.count, 1)
        let profile = try XCTUnwrap(store.saved.first?.first)
        XCTAssertEqual(profile.signature, Fix.signature(["D1"]))
        XCTAssertEqual(profile.windowRules.map(\.bundleIdentifier), ["com.a"])
        XCTAssertEqual(profile.windowRules.first?.targetDisplayUUID, "D1")
    }

    func test_exit_readsStatesBeforeStopping() {
        let session = makeSession()
        _ = session.enter()
        manager.states = [TrackedWindowState(window: windows[0], isLocked: true)]
        _ = session.exit()
        let calls = manager.calls
        let read = calls.lastIndex(of: "currentStates")
        let stop = calls.lastIndex(of: "stop")
        XCTAssertNotNil(read)
        XCTAssertNotNil(stop)
        XCTAssertLessThan(read ?? 0, stop ?? 0)
    }

    func test_exit_resultingProfilesEqualLoaded_doesNotSaveAndReturnsUnchanged() {
        let session = makeSession()
        _ = session.enter()
        manager.states = [TrackedWindowState(window: windows[0], isLocked: false)]
        XCTAssertEqual(session.exit(), .unchanged)
        XCTAssertTrue(store.saved.isEmpty)
        XCTAssertFalse(manager.isRunning)
        XCTAssertFalse(session.isActive)
    }

    func test_exit_noDisplays_stopsManagerWithoutSavingAndReturnsNoDisplays() {
        let session = makeSession()
        _ = session.enter()
        reader.signaturesToReturn = []
        manager.states = [TrackedWindowState(window: windows[0], isLocked: true)]
        XCTAssertEqual(session.exit(), .noDisplays)
        XCTAssertTrue(store.saved.isEmpty)
        XCTAssertFalse(manager.isRunning)
        XCTAssertFalse(session.isActive)
    }

    /// macOS rearranges windows when displays change, so saving would write
    /// moved frames into a profile the user was not editing.
    func test_exit_displaysChangedDuringSetup_stopsWithoutSavingAndReturnsDisplaysChanged() {
        let session = makeSession()
        _ = session.enter()
        reader.signaturesToReturn = [Fix.displaySignature("D1"), Fix.displaySignature("D2")]
        manager.states = [TrackedWindowState(window: windows[0], isLocked: true)]
        XCTAssertEqual(session.exit(), .displaysChanged)
        XCTAssertTrue(store.saved.isEmpty)
        XCTAssertFalse(manager.isRunning)
        XCTAssertFalse(session.isActive)
    }

    func test_exit_saveThrows_returnsSaveFailedAndStillStops() {
        store.saveError = FakeProfileStore.SaveError()
        let session = makeSession()
        _ = session.enter()
        manager.states = [TrackedWindowState(window: windows[0], isLocked: true)]
        XCTAssertEqual(session.exit(), .saveFailed)
        XCTAssertFalse(manager.isRunning)
        XCTAssertFalse(session.isActive)
    }

    func test_exit_loadThrows_returnsLoadFailedWithoutSavingAndStillStops() {
        let session = makeSession()
        _ = session.enter()
        store.loadError = ProfileStoreError.unreadable
        manager.states = [TrackedWindowState(window: windows[0], isLocked: true)]
        XCTAssertEqual(session.exit(), .loadFailed)
        XCTAssertTrue(store.saved.isEmpty)
        XCTAssertFalse(manager.isRunning)
        XCTAssertFalse(session.isActive)
    }

    func test_enter_loadThrows_stillStartsWithNothingPreLocked() {
        store.loadError = ProfileStoreError.unreadable
        let session = makeSession()
        XCTAssertEqual(session.enter(), .started(windowCount: 2))
        XCTAssertEqual(manager.initialLocks, [false, false])
        XCTAssertTrue(session.isActive)
    }

    // MARK: round trip

    func test_roundTrip_savedProfileThroughFileStore_premarksSameWindowOnNextEnter() {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SetupSessionTests-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }

        let first = makeSession(store: FileProfileStore(directoryURL: dir))
        _ = first.enter()
        manager.states = [
            TrackedWindowState(window: windows[0], isLocked: true),
            TrackedWindowState(window: windows[1], isLocked: false),
        ]
        XCTAssertEqual(first.exit(), .saved(lockedCount: 1))

        manager = FakeSetupOverlayManager()
        let second = makeSession(store: FileProfileStore(directoryURL: dir))
        _ = second.enter()
        XCTAssertEqual(manager.initialLocks, [true, false])
    }
}
