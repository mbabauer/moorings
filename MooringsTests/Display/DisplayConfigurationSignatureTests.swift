import XCTest
@testable import Moorings

final class DisplayConfigurationSignatureTests: XCTestCase {
    // MARK: - Order Independence Tests

    func test_configuration_orderIndependentSingleDisplay() {
        let display = DisplaySignature(
            uuidString: "ABC-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let config1 = DisplayConfigurationSignature(displays: [display])
        let config2 = DisplayConfigurationSignature(displays: [display])

        XCTAssertEqual(config1.stableID, config2.stableID)
    }

    func test_configuration_orderIndependentMultipleDisplays() {
        let display1 = DisplaySignature(
            uuidString: "ABC-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "XYZ-789",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )
        let display3 = DisplaySignature(
            uuidString: "DEF-456",
            vendorNumber: 150,
            modelNumber: 250,
            serialNumber: 350
        )

        let config1 = DisplayConfigurationSignature(displays: [display1, display2, display3])
        let config2 = DisplayConfigurationSignature(displays: [display3, display1, display2])
        let config3 = DisplayConfigurationSignature(displays: [display2, display3, display1])

        XCTAssertEqual(config1.stableID, config2.stableID)
        XCTAssertEqual(config2.stableID, config3.stableID)
        XCTAssertEqual(config1.stableID, config3.stableID)
    }

    func test_configuration_orderIndependentThreeIdenticalExceptUUID() {
        let displays = [
            DisplaySignature(
                uuidString: "UUID-A",
                vendorNumber: 100,
                modelNumber: 200,
                serialNumber: 300
            ),
            DisplaySignature(
                uuidString: "UUID-Z",
                vendorNumber: 100,
                modelNumber: 200,
                serialNumber: 300
            ),
        ]

        let config1 = DisplayConfigurationSignature(displays: displays)
        let config2 = DisplayConfigurationSignature(displays: displays.reversed())

        XCTAssertEqual(config1.stableID, config2.stableID)
    }

    // MARK: - Determinism Tests

    func test_configuration_determinismSameInput() {
        let displays = [
            DisplaySignature(
                uuidString: "ABC-123",
                vendorNumber: 100,
                modelNumber: 200,
                serialNumber: 300
            ),
            DisplaySignature(
                uuidString: "XYZ-789",
                vendorNumber: 111,
                modelNumber: 222,
                serialNumber: 333
            ),
        ]

        let config1 = DisplayConfigurationSignature(displays: displays)
        let config2 = DisplayConfigurationSignature(displays: displays)

        XCTAssertEqual(config1.stableID, config2.stableID)
    }

    func test_configuration_determinismMultipleConstructions() {
        let displays = [
            DisplaySignature(
                uuidString: "UUID-1",
                vendorNumber: 1,
                modelNumber: 1,
                serialNumber: 1
            ),
        ]

        var stableIDs: [String] = []
        for _ in 0..<10 {
            let config = DisplayConfigurationSignature(displays: displays)
            stableIDs.append(config.stableID)
        }

        // All 10 constructions should produce identical stableID
        let uniqueIDs = Set(stableIDs)
        XCTAssertEqual(uniqueIDs.count, 1, "Expected all stable IDs to be identical")
    }

    // MARK: - Sensitivity Tests (Hardware Identity Fields)

    func test_configuration_sensitivityDifferentUUID() {
        let display1 = DisplaySignature(
            uuidString: "UUID-AAA",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-BBB",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertNotEqual(config1.stableID, config2.stableID)
    }

    func test_configuration_sensitivityDifferentVendor() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 999,
            modelNumber: 200,
            serialNumber: 300
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertNotEqual(config1.stableID, config2.stableID)
    }

    func test_configuration_sensitivityDifferentModel() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 999,
            serialNumber: 300
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertNotEqual(config1.stableID, config2.stableID)
    }

    func test_configuration_sensitivityDifferentSerial() {
        let display1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 999
        )

        let config1 = DisplayConfigurationSignature(displays: [display1])
        let config2 = DisplayConfigurationSignature(displays: [display2])

        XCTAssertNotEqual(config1.stableID, config2.stableID)
    }
}
