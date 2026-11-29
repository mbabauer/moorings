import XCTest
@testable import Moorings

final class DisplayConfigSignatureGeometryTests: XCTestCase {
    // MARK: - Non-Sensitivity Tests (Geometry/UI Fields)

    func test_configuration_nonSensitivityWidthPx() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 2560,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertEqual(config1.stableID, config2.stableID, "widthPx should not affect stableID")
    }

    func test_configuration_nonSensitivityHeightPx() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 2160,
            isMain: false,
            localizedName: nil
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertEqual(config1.stableID, config2.stableID, "heightPx should not affect stableID")
    }

    func test_configuration_nonSensitivityIsMain() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true,
            localizedName: nil
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertEqual(config1.stableID, config2.stableID, "isMain should not affect stableID")
    }

    func test_configuration_nonSensitivityLocalizedName() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: "Built-in Display"
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: "External Monitor"
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertEqual(config1.stableID, config2.stableID, "localizedName should not affect stableID")
    }

    func test_configuration_nonSensitivityMultipleGeometryChanges() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: "Monitor A"
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 2560,
            heightPx: 1440,
            isMain: true,
            localizedName: "Monitor B"
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertEqual(config1.stableID, config2.stableID, "All geometry changes combined should not affect stableID")
    }
}
