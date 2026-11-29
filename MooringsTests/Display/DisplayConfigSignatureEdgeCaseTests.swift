import XCTest
@testable import Moorings

final class DisplayConfigSignatureEdgeCaseTests: XCTestCase {
    // MARK: - Edge Cases

    func test_configuration_emptyDisplayArray() {
        let config = DisplayConfigurationSignature(displays: [])
        XCTAssertNotNil(config.stableID)
        XCTAssertFalse(config.stableID.isEmpty)
    }

    func test_configuration_emptyDisplayArrayDeterminism() {
        let config1 = DisplayConfigurationSignature(displays: [])
        let config2 = DisplayConfigurationSignature(displays: [])

        XCTAssertEqual(config1.stableID, config2.stableID)
    }

    func test_configuration_singleDisplay() {
        let display = DisplaySignature(
            uuidString: "SINGLE-UUID",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let config = DisplayConfigurationSignature(displays: [display])

        XCTAssertEqual(config.displays.count, 1)
        XCTAssertNotNil(config.stableID)
        XCTAssertFalse(config.stableID.isEmpty)
    }

    func test_configuration_twoDisplays() {
        let display1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )
        let config = DisplayConfigurationSignature(displays: [display1, display2])

        XCTAssertEqual(config.displays.count, 2)
        XCTAssertNotNil(config.stableID)
    }

    func test_configuration_manyDisplays() {
        var displays: [DisplaySignature] = []
        for index in 0..<10 {
            displays.append(DisplaySignature(
                uuidString: "UUID-\(index)",
                vendorNumber: UInt32(index),
                modelNumber: UInt32(index * 2),
                serialNumber: UInt32(index * 3)
            ))
        }
        let config = DisplayConfigurationSignature(displays: displays)

        XCTAssertEqual(config.displays.count, 10)
        XCTAssertNotNil(config.stableID)
    }

    // MARK: - Sorting Verification

    func test_configuration_displaysAreSorted() {
        let display1 = DisplaySignature(
            uuidString: "Z-UUID",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "A-UUID",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )
        let display3 = DisplaySignature(
            uuidString: "M-UUID",
            vendorNumber: 150,
            modelNumber: 250,
            serialNumber: 350
        )

        let config = DisplayConfigurationSignature(displays: [display1, display2, display3])

        XCTAssertEqual(config.displays[0].uuidString, "A-UUID")
        XCTAssertEqual(config.displays[1].uuidString, "M-UUID")
        XCTAssertEqual(config.displays[2].uuidString, "Z-UUID")
    }

    func test_configuration_stableIDFormatIsHexadecimal() {
        let display = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let config = DisplayConfigurationSignature(displays: [display])

        // SHA256 produces 64 hex characters
        XCTAssertEqual(config.stableID.count, 64, "SHA256 hash should produce 64 hex characters")

        // Verify all characters are hex
        let hexCharset = CharacterSet(charactersIn: "0123456789abcdef")
        let stableIDCharset = CharacterSet(charactersIn: config.stableID)
        XCTAssertTrue(stableIDCharset.isSubset(of: hexCharset), "stableID should contain only hexadecimal characters")
    }

    func test_configuration_equatableByValue() {
        let displays1 = [
            DisplaySignature(uuidString: "UUID-A", vendorNumber: 100, modelNumber: 200, serialNumber: 300),
            DisplaySignature(uuidString: "UUID-B", vendorNumber: 111, modelNumber: 222, serialNumber: 333),
        ]
        let displays2 = [
            DisplaySignature(uuidString: "UUID-A", vendorNumber: 100, modelNumber: 200, serialNumber: 300),
            DisplaySignature(uuidString: "UUID-B", vendorNumber: 111, modelNumber: 222, serialNumber: 333),
        ]

        let config1 = DisplayConfigurationSignature(displays: displays1)
        let config2 = DisplayConfigurationSignature(displays: displays2)

        XCTAssertEqual(config1, config2)
    }

    func test_configuration_notEquatableWhenDifferentDisplays() {
        let display1 = DisplaySignature(uuidString: "UUID-A", vendorNumber: 100, modelNumber: 200, serialNumber: 300)
        let display2 = DisplaySignature(uuidString: "UUID-B", vendorNumber: 111, modelNumber: 222, serialNumber: 333)
        let display3 = DisplaySignature(uuidString: "UUID-C", vendorNumber: 150, modelNumber: 250, serialNumber: 350)

        let config1 = DisplayConfigurationSignature(displays: [display1, display2])
        let config2 = DisplayConfigurationSignature(displays: [display1, display3])

        XCTAssertNotEqual(config1, config2)
    }
}
