import XCTest
@testable import Moorings

final class AppPreferencesTests: XCTestCase {
    private var testDefaults: UserDefaults!

    override func setUp() {
        super.setUp()
        // Create an isolated UserDefaults instance for testing
        let testSuiteName = "test-preferences-\(UUID().uuidString)"
        testDefaults = UserDefaults(suiteName: testSuiteName)!
        // Ensure it's clean
        testDefaults.removePersistentDomain(forName: testSuiteName)
        testDefaults = UserDefaults(suiteName: testSuiteName)!
    }

    override func tearDown() {
        // Clean up test defaults
        let testSuiteName = "test-preferences"
        testDefaults.removePersistentDomain(forName: testSuiteName)
        super.tearDown()
    }

    // MARK: - ActiveProfileID Tests

    func test_activeProfileID_getSetRoundTrip() throws {
        var prefs = AppPreferences(defaults: testDefaults)
        let testUUID = try XCTUnwrap(UUID(uuidString: "12345678-1234-1234-1234-123456789012"))

        prefs.activeProfileID = testUUID
        XCTAssertEqual(prefs.activeProfileID, testUUID)
    }

    func test_activeProfileID_defaultIsNil() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertNil(prefs.activeProfileID)
    }

    func test_activeProfileID_canBeSetToNil() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testUUID = UUID()

        prefs.activeProfileID = testUUID
        XCTAssertNotNil(prefs.activeProfileID)

        prefs.activeProfileID = nil
        XCTAssertNil(prefs.activeProfileID)
    }

    // MARK: - OverlayColorHexStateA Tests

    func test_overlayColorHexStateA_defaultValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertEqual(prefs.overlayColorHexStateA, AppPreferences.defaultOverlayColorHexStateA)
    }

    func test_overlayColorHexStateA_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testColor = "#123456"

        prefs.overlayColorHexStateA = testColor
        XCTAssertEqual(prefs.overlayColorHexStateA, testColor)
    }

    func test_overlayColorHexStateA_presistsSeparatelyFromOthers() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.overlayColorHexStateA = "#111111"
        prefs.overlayColorHexStateB = "#222222"
        prefs.overlayColorHexStateC = "#333333"

        XCTAssertEqual(prefs.overlayColorHexStateA, "#111111")
        XCTAssertEqual(prefs.overlayColorHexStateB, "#222222")
        XCTAssertEqual(prefs.overlayColorHexStateC, "#333333")
    }

    // MARK: - OverlayColorHexStateB Tests

    func test_overlayColorHexStateB_defaultValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertEqual(prefs.overlayColorHexStateB, AppPreferences.defaultOverlayColorHexStateB)
    }

    func test_overlayColorHexStateB_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testColor = "#FF6347"

        prefs.overlayColorHexStateB = testColor
        XCTAssertEqual(prefs.overlayColorHexStateB, testColor)
    }

    // MARK: - OverlayColorHexStateC Tests

    func test_overlayColorHexStateC_defaultValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertEqual(prefs.overlayColorHexStateC, AppPreferences.defaultOverlayColorHexStateC)
    }

    func test_overlayColorHexStateC_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testColor = "#00FF00"

        prefs.overlayColorHexStateC = testColor
        XCTAssertEqual(prefs.overlayColorHexStateC, testColor)
    }

    // MARK: - PollingEnabled Tests

    func test_pollingEnabled_defaultTrue() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertTrue(prefs.pollingEnabled)
    }

    func test_pollingEnabled_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.pollingEnabled = false
        XCTAssertFalse(prefs.pollingEnabled)

        prefs.pollingEnabled = true
        XCTAssertTrue(prefs.pollingEnabled)
    }

    // MARK: - PollingFrequencyHz Tests

    func test_pollingFrequencyHz_defaultValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertEqual(prefs.pollingFrequencyHz, AppPreferences.defaultPollingFrequencyHz)
    }

    func test_pollingFrequencyHz_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testFrequency: Double = 60

        prefs.pollingFrequencyHz = testFrequency
        XCTAssertEqual(prefs.pollingFrequencyHz, testFrequency)
    }

    func test_pollingFrequencyHz_zeroIsInvalid() {
        // Per the comment in AppPreferences, a stored 0 is indistinguishable from "never set"
        // and falls back to the default.
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.pollingFrequencyHz = 0
        // Should fall back to default, not preserve 0
        XCTAssertEqual(prefs.pollingFrequencyHz, AppPreferences.defaultPollingFrequencyHz)
    }

    func test_pollingFrequencyHz_negativeNotStored() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.pollingFrequencyHz = -10
        // Negative values are stored as-is, but the getter checks `stored > 0`
        // So negative values should trigger the fallback
        let result = prefs.pollingFrequencyHz
        XCTAssertEqual(result, AppPreferences.defaultPollingFrequencyHz)
    }

    func test_pollingFrequencyHz_smallPositiveValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testFrequency = 0.1

        prefs.pollingFrequencyHz = testFrequency
        XCTAssertEqual(prefs.pollingFrequencyHz, testFrequency)
    }

    func test_pollingFrequencyHz_largeValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testFrequency: Double = 1000

        prefs.pollingFrequencyHz = testFrequency
        XCTAssertEqual(prefs.pollingFrequencyHz, testFrequency)
    }

    // MARK: - LaunchAtLoginEnabled Tests

    func test_launchAtLoginEnabled_defaultFalse() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertFalse(prefs.launchAtLoginEnabled)
    }

    func test_launchAtLoginEnabled_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.launchAtLoginEnabled = true
        XCTAssertTrue(prefs.launchAtLoginEnabled)

        prefs.launchAtLoginEnabled = false
        XCTAssertFalse(prefs.launchAtLoginEnabled)
    }

    // MARK: - RestoreOnLaunchEnabled Tests

    func test_restoreOnLaunchEnabled_defaultTrue() {
        let prefs = AppPreferences(defaults: testDefaults)
        XCTAssertTrue(prefs.restoreOnLaunchEnabled)
    }

    func test_restoreOnLaunchEnabled_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.restoreOnLaunchEnabled = false
        XCTAssertFalse(prefs.restoreOnLaunchEnabled)

        prefs.restoreOnLaunchEnabled = true
        XCTAssertTrue(prefs.restoreOnLaunchEnabled)
    }

    func test_restoreOnLaunchEnabled_readsValueWrittenUnderItsKey() {
        testDefaults.set(false, forKey: AppPreferenceKey.restoreOnLaunchEnabled)
        XCTAssertFalse(AppPreferences(defaults: testDefaults).restoreOnLaunchEnabled)
    }

    // MARK: - OnboardingComplete Tests

    func test_onboardingComplete_defaultFalse() {
        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertFalse(prefs.onboardingComplete)
    }

    func test_onboardingComplete_getSetRoundTrip() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.onboardingComplete = true
        XCTAssertTrue(prefs.onboardingComplete)

        prefs.onboardingComplete = false
        XCTAssertFalse(prefs.onboardingComplete)
    }

    // MARK: - Integration Tests (Multiple Preferences)

    func test_allPreferences_canBeSetIndependently() throws {
        var prefs = AppPreferences(defaults: testDefaults)

        let testUUID = try XCTUnwrap(UUID(uuidString: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"))
        prefs.activeProfileID = testUUID
        prefs.overlayColorHexStateA = "#AAAAAA"
        prefs.overlayColorHexStateB = "#BBBBBB"
        prefs.overlayColorHexStateC = "#CCCCCC"
        prefs.pollingEnabled = false
        prefs.pollingFrequencyHz = 15.5
        prefs.launchAtLoginEnabled = true
        prefs.onboardingComplete = true

        XCTAssertEqual(prefs.activeProfileID, testUUID)
        XCTAssertEqual(prefs.overlayColorHexStateA, "#AAAAAA")
        XCTAssertEqual(prefs.overlayColorHexStateB, "#BBBBBB")
        XCTAssertEqual(prefs.overlayColorHexStateC, "#CCCCCC")
        XCTAssertFalse(prefs.pollingEnabled)
        XCTAssertEqual(prefs.pollingFrequencyHz, 15.5)
        XCTAssertTrue(prefs.launchAtLoginEnabled)
        XCTAssertTrue(prefs.onboardingComplete)
    }

    func test_newPreferencesInstance_readsStoredValues() throws {
        var prefs1 = AppPreferences(defaults: testDefaults)

        let testUUID = try XCTUnwrap(UUID(uuidString: "12121212-3434-5656-7878-9a9a9a9a9a9a"))
        prefs1.activeProfileID = testUUID
        prefs1.overlayColorHexStateA = "#FEDCBA"
        prefs1.pollingEnabled = false
        prefs1.launchAtLoginEnabled = true

        // Create a new instance with the same defaults
        let prefs2 = AppPreferences(defaults: testDefaults)

        XCTAssertEqual(prefs2.activeProfileID, testUUID)
        XCTAssertEqual(prefs2.overlayColorHexStateA, "#FEDCBA")
        XCTAssertFalse(prefs2.pollingEnabled)
        XCTAssertTrue(prefs2.launchAtLoginEnabled)
    }

    // MARK: - Default Constants Tests

    func test_defaultOverlayColorHexStateA_isValidHex() {
        let hex = AppPreferences.defaultOverlayColorHexStateA
        XCTAssertTrue(hex.hasPrefix("#"))
        XCTAssertEqual(hex.count, 7) // "#" + 6 hex digits
    }

    func test_defaultOverlayColorHexStateB_isValidHex() {
        let hex = AppPreferences.defaultOverlayColorHexStateB
        XCTAssertTrue(hex.hasPrefix("#"))
        XCTAssertEqual(hex.count, 7)
    }

    func test_defaultOverlayColorHexStateC_isValidHex() {
        let hex = AppPreferences.defaultOverlayColorHexStateC
        XCTAssertTrue(hex.hasPrefix("#"))
        XCTAssertEqual(hex.count, 7)
    }

    func test_defaultPollingFrequencyHz_isPositive() {
        XCTAssertGreaterThan(AppPreferences.defaultPollingFrequencyHz, 0)
    }

    // MARK: - Edge Cases

    func test_activeProfileID_invalidUUIDString_returnsNil() {
        // Directly manipulate the underlying defaults to simulate corruption
        testDefaults.set("not-a-uuid", forKey: AppPreferenceKey.activeProfileID)

        var prefs = AppPreferences(defaults: testDefaults)
        XCTAssertNil(prefs.activeProfileID)
    }

    func test_colorPreferences_emptyString() {
        var prefs = AppPreferences(defaults: testDefaults)

        prefs.overlayColorHexStateA = ""
        XCTAssertEqual(prefs.overlayColorHexStateA, "")
    }

    func test_pollingFrequencyHz_fractionalValue() {
        var prefs = AppPreferences(defaults: testDefaults)
        let testFrequency = 33.333

        prefs.pollingFrequencyHz = testFrequency
        XCTAssertEqual(prefs.pollingFrequencyHz, testFrequency)
    }
}
