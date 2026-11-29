import AppKit
import CoreGraphics
import XCTest
@testable import Moorings

// MARK: - Mocks

final class MockDisplayConfigurationReader: DisplayConfigurationReading {
    var callCount = 0
    var signaturesToReturn: [DisplaySignature] = []

    func currentDisplaySignatures() -> [DisplaySignature] {
        callCount += 1
        return signaturesToReturn
    }
}

final class MockReconfigurationRegistrar: DisplayReconfigurationRegistering {
    var registeredUserInfos: [UnsafeMutableRawPointer?] = []
    var removedUserInfos: [UnsafeMutableRawPointer?] = []

    func register(
        _: @escaping CGDisplayReconfigurationCallBack,
        userInfo: UnsafeMutableRawPointer?
    ) -> CGError {
        registeredUserInfos.append(userInfo)
        return .success
    }

    func remove(_: @escaping CGDisplayReconfigurationCallBack, userInfo: UnsafeMutableRawPointer?) {
        removedUserInfos.append(userInfo)
    }
}

// MARK: - Tests

final class DisplayChangeMonitorTests: XCTestCase {
    private var reader: MockDisplayConfigurationReader!
    private var scheduler: ManualScheduler!
    private var center: NotificationCenter!
    private var workspaceCenter: NotificationCenter!
    private var registrar: MockReconfigurationRegistrar!
    private var evaluations: [DisplayConfigurationSignature] = []

    override func setUp() {
        super.setUp()
        reader = MockDisplayConfigurationReader()
        scheduler = ManualScheduler()
        center = NotificationCenter()
        workspaceCenter = NotificationCenter()
        registrar = MockReconfigurationRegistrar()
        evaluations = []
    }

    private func makeMonitor(debounceInterval: TimeInterval? = nil) -> DisplayChangeMonitor {
        let monitor = if let debounceInterval {
            DisplayChangeMonitor(
                reader: reader,
                debounceInterval: debounceInterval,
                scheduler: scheduler,
                notificationCenter: center,
                workspaceNotificationCenter: workspaceCenter,
                callbackRegistrar: registrar
            )
        } else {
            DisplayChangeMonitor(
                reader: reader,
                scheduler: scheduler,
                notificationCenter: center,
                workspaceNotificationCenter: workspaceCenter,
                callbackRegistrar: registrar
            )
        }
        monitor.onConfigurationChanged = { [weak self] in self?.evaluations.append($0) }
        return monitor
    }

    private func postScreenParameters() {
        center.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        drainMainQueue()
    }

    private func postWake() {
        workspaceCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        drainMainQueue()
    }

    /// Observers are registered with `queue: .main`; let any queued delivery
    /// run without waiting on time.
    private func drainMainQueue() {
        RunLoop.main.run(until: Date())
    }

    private func signature(_ id: String, _ number: UInt32) -> DisplaySignature {
        DisplaySignature(uuidString: id, vendorNumber: number, modelNumber: number, serialNumber: number)
    }

    // MARK: - Registration

    func test_start_registersCallbackExactlyOnce() {
        let monitor = makeMonitor()

        monitor.start()
        monitor.start()

        XCTAssertEqual(registrar.registeredUserInfos.count, 1)
        monitor.stop()
    }

    func test_stop_removesCallbackWithSameUserInfo() throws {
        let monitor = makeMonitor()
        monitor.start()
        let registered = try XCTUnwrap(XCTUnwrap(registrar.registeredUserInfos.first))

        monitor.stop()

        XCTAssertEqual(registrar.removedUserInfos.count, 1)
        XCTAssertEqual(registrar.removedUserInfos.first, registered)
    }

    func test_stop_withoutStart_doesNotRemoveCallback() {
        let monitor = makeMonitor()

        monitor.stop()

        XCTAssertTrue(registrar.removedUserInfos.isEmpty)
    }

    // MARK: - Debounce

    func test_event_schedulesWithDefaultDebounceInterval() {
        let monitor = makeMonitor()

        monitor.handleReconfiguration(flags: [])

        XCTAssertEqual(scheduler.scheduledDelays, [0.4])
    }

    func test_event_schedulesWithConfiguredDebounceInterval() {
        let monitor = makeMonitor(debounceInterval: 1.5)

        monitor.handleReconfiguration(flags: [])

        XCTAssertEqual(scheduler.scheduledDelays, [1.5])
    }

    func test_rapidMixedEvents_produceExactlyOneEvaluation() {
        let monitor = makeMonitor()
        monitor.start()

        postScreenParameters()
        monitor.handleReconfiguration(flags: [.addFlag])
        postWake()
        monitor.handleReconfiguration(flags: [.movedFlag])
        postScreenParameters()
        scheduler.advance(by: 0.5)

        XCTAssertEqual(evaluations.count, 1)
        XCTAssertEqual(reader.callCount, 1)
        monitor.stop()
    }

    func test_rapidEvents_doNotEvaluateBeforeIntervalElapses() {
        let monitor = makeMonitor()

        monitor.handleReconfiguration(flags: [])
        scheduler.advance(by: 0.39)

        XCTAssertTrue(evaluations.isEmpty)
    }

    func test_eventsSeparatedByMoreThanInterval_produceTwoEvaluations() {
        let monitor = makeMonitor()

        monitor.handleReconfiguration(flags: [])
        scheduler.advance(by: 0.5)
        monitor.handleReconfiguration(flags: [])
        scheduler.advance(by: 0.5)

        XCTAssertEqual(evaluations.count, 2)
    }

    func test_handleReconfiguration_withBeginFlag_schedulesNothing() {
        let monitor = makeMonitor()

        monitor.handleReconfiguration(flags: .beginConfigurationFlag)
        scheduler.advance(by: 5)

        XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
        XCTAssertTrue(evaluations.isEmpty)
    }

    // MARK: - Stop

    func test_stop_beforeDebounceFires_producesNoEvaluation() {
        let monitor = makeMonitor()
        monitor.start()
        monitor.handleReconfiguration(flags: [])

        monitor.stop()
        scheduler.advance(by: 5)

        XCTAssertTrue(evaluations.isEmpty)
    }

    func test_handleReconfiguration_afterStop_producesNoEvaluation() {
        let monitor = makeMonitor()
        monitor.start()
        monitor.stop()

        monitor.handleReconfiguration(flags: [])
        scheduler.advance(by: 5)

        XCTAssertTrue(evaluations.isEmpty)
    }

    func test_notifications_afterStop_produceNoEvaluation() {
        let monitor = makeMonitor()
        monitor.start()
        monitor.stop()

        postScreenParameters()
        postWake()
        scheduler.advance(by: 5)

        XCTAssertTrue(evaluations.isEmpty)
    }

    // MARK: - Manual evaluation

    func test_logCurrentSignaturesNow_bypassesDebounce() {
        let monitor = makeMonitor(debounceInterval: 10)

        monitor.logCurrentSignaturesNow()

        XCTAssertEqual(evaluations.count, 1)
        XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
    }

    // MARK: - Signature content

    func test_evaluation_publishesReaderSignatures() {
        reader.signaturesToReturn = [signature("UUID-1", 1), signature("UUID-2", 2)]
        let monitor = makeMonitor()

        monitor.logCurrentSignaturesNow()

        XCTAssertEqual(evaluations.first?.displays.map(\.uuidString), ["UUID-1", "UUID-2"])
    }

    func test_evaluation_withNoDisplays_publishesEmptySignature() {
        reader.signaturesToReturn = []
        let monitor = makeMonitor()

        monitor.logCurrentSignaturesNow()

        XCTAssertEqual(evaluations.count, 1)
        XCTAssertEqual(evaluations.first?.displays.count, 0)
    }

    func test_evaluation_unchangedDisplays_producesSameStableID() {
        reader.signaturesToReturn = [signature("UUID-1", 1), signature("UUID-2", 2)]
        let monitor = makeMonitor()

        monitor.logCurrentSignaturesNow()
        monitor.logCurrentSignaturesNow()

        XCTAssertEqual(evaluations.count, 2)
        XCTAssertEqual(evaluations[0].stableID, evaluations[1].stableID)
    }

    func test_evaluation_readsReaderStateAtEvaluationTime() {
        reader.signaturesToReturn = [signature("UUID-1", 1)]
        let monitor = makeMonitor()
        monitor.handleReconfiguration(flags: [])

        reader.signaturesToReturn = [signature("UUID-2", 2), signature("UUID-3", 3)]
        scheduler.advance(by: 0.5)

        XCTAssertEqual(evaluations.first?.displays.count, 2)
    }
}
