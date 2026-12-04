import XCTest
@testable import Moorings

@MainActor
private final class FakeLoginItem: LoginItemManaging {
    struct Failure: Error {}

    var status: LoginItemStatus = .disabled
    var statusAfterRegister: LoginItemStatus = .enabled
    var registerFails = false
    var unregisterFails = false
    private(set) var registerCallCount = 0
    private(set) var unregisterCallCount = 0
    private(set) var openSettingsCallCount = 0

    func register() throws {
        registerCallCount += 1
        status = statusAfterRegister
        if registerFails {
            throw Failure()
        }
    }

    func unregister() throws {
        unregisterCallCount += 1
        if unregisterFails {
            throw Failure()
        }
        status = .disabled
    }

    func openSystemSettings() {
        openSettingsCallCount += 1
    }
}

@MainActor
final class LoginItemModelTests: XCTestCase {
    private var loginItem: FakeLoginItem!

    override func setUp() {
        super.setUp()
        loginItem = FakeLoginItem()
    }

    func test_init_showsSystemStatusWithoutChangingIt() {
        loginItem.status = .enabled
        XCTAssertTrue(LoginItemModel(loginItem: loginItem).isOn)
        XCTAssertEqual(loginItem.registerCallCount, 0)
        XCTAssertEqual(loginItem.unregisterCallCount, 0)
    }

    func test_setEnabled_true_registersAndTurnsOn() {
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(true)
        XCTAssertEqual(loginItem.registerCallCount, 1)
        XCTAssertTrue(sut.isOn)
        XCTAssertFalse(sut.didFail)
    }

    func test_setEnabled_false_unregistersAndTurnsOff() {
        loginItem.status = .enabled
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(false)
        XCTAssertEqual(loginItem.unregisterCallCount, 1)
        XCTAssertFalse(sut.isOn)
        XCTAssertFalse(sut.didFail)
    }

    func test_setEnabled_awaitingApproval_staysOnAndCanBeTurnedOff() {
        loginItem.statusAfterRegister = .requiresApproval
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(true)
        XCTAssertEqual(sut.status, .requiresApproval)
        XCTAssertTrue(sut.isOn)

        sut.setEnabled(false)
        XCTAssertEqual(loginItem.unregisterCallCount, 1)
        XCTAssertFalse(sut.isOn)
    }

    func test_setEnabled_registerThrowsButAwaitsApproval_isNotAFailure() {
        loginItem.statusAfterRegister = .requiresApproval
        loginItem.registerFails = true
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(true)
        XCTAssertEqual(sut.status, .requiresApproval)
        XCTAssertFalse(sut.didFail)
    }

    func test_setEnabled_registerFails_reportsFailureAndStaysOff() {
        loginItem.statusAfterRegister = .disabled
        loginItem.registerFails = true
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(true)
        XCTAssertTrue(sut.didFail)
        XCTAssertFalse(sut.isOn)
    }

    func test_setEnabled_unregisterFails_reportsFailureAndStaysOn() {
        loginItem.status = .enabled
        loginItem.unregisterFails = true
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(false)
        XCTAssertTrue(sut.didFail)
        XCTAssertTrue(sut.isOn)
    }

    func test_setEnabled_systemAlreadyInRequestedState_onlyUpdatesStatus() {
        let sut = LoginItemModel(loginItem: loginItem)
        loginItem.status = .enabled
        sut.setEnabled(true)
        XCTAssertEqual(loginItem.registerCallCount, 0)
        XCTAssertTrue(sut.isOn)
    }

    func test_refresh_picksUpChangeMadeInSystemSettings() {
        loginItem.status = .enabled
        let sut = LoginItemModel(loginItem: loginItem)
        XCTAssertTrue(sut.isOn)
        loginItem.status = .disabled
        sut.refresh()
        XCTAssertFalse(sut.isOn)
    }

    func test_refresh_statusUnchanged_clearsEarlierFailure() {
        loginItem.statusAfterRegister = .disabled
        loginItem.registerFails = true
        let sut = LoginItemModel(loginItem: loginItem)
        sut.setEnabled(true)
        XCTAssertTrue(sut.didFail)
        sut.refresh()
        XCTAssertFalse(sut.didFail)
    }

    func test_openSystemSettings_opensOnce() {
        LoginItemModel(loginItem: loginItem).openSystemSettings()
        XCTAssertEqual(loginItem.openSettingsCallCount, 1)
    }
}
