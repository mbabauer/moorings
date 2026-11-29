import CoreGraphics
import XCTest
@testable import Moorings

final class SetupOverlayPaletteTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "SetupOverlayPaletteTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func test_from_validStoredHex_usesStateAForUnlockedAndStateCForLocked() {
        var prefs = AppPreferences(defaults: defaults)
        prefs.overlayColorHexStateA = "#112233"
        prefs.overlayColorHexStateC = "#445566"
        let palette = SetupOverlayPalette.from(preferences: prefs)
        XCTAssertEqual(palette.unlocked, HexColor.cgColor(from: "#112233"))
        XCTAssertEqual(palette.locked, HexColor.cgColor(from: "#445566"))
        XCTAssertNotNil(HexColor.cgColor(from: "#112233"))
    }

    func test_from_invalidStoredHex_fallsBackToDefaults() {
        var prefs = AppPreferences(defaults: defaults)
        prefs.overlayColorHexStateA = "nope"
        prefs.overlayColorHexStateC = "#12"
        let palette = SetupOverlayPalette.from(preferences: prefs)
        XCTAssertEqual(palette.unlocked, HexColor.cgColor(from: AppPreferences.defaultOverlayColorHexStateA))
        XCTAssertEqual(palette.locked, HexColor.cgColor(from: AppPreferences.defaultOverlayColorHexStateC))
        XCTAssertNotNil(HexColor.cgColor(from: AppPreferences.defaultOverlayColorHexStateA))
    }
}
