import XCTest
@testable import Moorings

final class DisplaySignatureCodableTests: XCTestCase {
    // MARK: - DisplaySignature Codable Tests

    func test_displaySignature_roundTrip_preservesAllFields() throws {
        let original = DisplaySignature(
            uuidString: "550e8400-e29b-41d4-a716-446655440000",
            vendorNumber: 1234,
            modelNumber: 5678,
            serialNumber: 9999,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true,
            localizedName: "Built-in Display"
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplaySignature.self, from: encoded)

        XCTAssertEqual(decoded.uuidString, original.uuidString)
        XCTAssertEqual(decoded.vendorNumber, original.vendorNumber)
        XCTAssertEqual(decoded.modelNumber, original.modelNumber)
        XCTAssertEqual(decoded.serialNumber, original.serialNumber)
        XCTAssertEqual(decoded.widthPx, original.widthPx)
        XCTAssertEqual(decoded.heightPx, original.heightPx)
        XCTAssertEqual(decoded.isMain, original.isMain)
        XCTAssertEqual(decoded.localizedName, original.localizedName)
    }

    func test_displaySignature_roundTrip_withNullLocalizedName() throws {
        let original = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 2560,
            heightPx: 1440,
            isMain: false,
            localizedName: nil
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplaySignature.self, from: encoded)

        XCTAssertEqual(decoded, original)
        XCTAssertNil(decoded.localizedName)
    }

    func test_displaySignature_roundTrip_distinctCoordinateValues() throws {
        // Ensure x/y and width/height are in the correct order (e.g., not swapped)
        let original = DisplaySignature(
            uuidString: "UUID-TEST",
            vendorNumber: 1,
            modelNumber: 2,
            serialNumber: 3,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true,
            localizedName: "Test Display"
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplaySignature.self, from: encoded)

        // Verify each field is in the correct position
        XCTAssertEqual(decoded.widthPx, 1920)
        XCTAssertEqual(decoded.heightPx, 1080)
        XCTAssertNotEqual(decoded.widthPx, decoded.heightPx)
    }

    // MARK: - DisplayConfigurationSignature Codable Tests

    func test_displayConfigurationSignature_roundTrip_preservesDisplays() throws {
        let original = DisplayConfigurationSignature(
            displays: [
                DisplaySignature(
                    uuidString: "UUID-A",
                    vendorNumber: 100,
                    modelNumber: 200,
                    serialNumber: 300
                ),
                DisplaySignature(
                    uuidString: "UUID-B",
                    vendorNumber: 111,
                    modelNumber: 222,
                    serialNumber: 333
                ),
            ]
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: encoded)

        XCTAssertEqual(decoded.displays.count, 2)
        XCTAssertEqual(decoded.displays[0].uuidString, "UUID-A")
        XCTAssertEqual(decoded.displays[1].uuidString, "UUID-B")
    }

    func test_displayConfigurationSignature_roundTrip_stableIDRecomputed() throws {
        let original = DisplayConfigurationSignature(
            displays: [
                DisplaySignature(
                    uuidString: "UUID-123",
                    vendorNumber: 100,
                    modelNumber: 200,
                    serialNumber: 300
                ),
            ]
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: encoded)

        // The stableID should be recomputed on decode and match the original
        XCTAssertEqual(decoded.stableID, original.stableID)
    }

    func test_displayConfigurationSignature_roundTrip_stableIDNotSerialized() throws {
        let signature = DisplayConfigurationSignature(
            displays: [
                DisplaySignature(
                    uuidString: "UUID-123",
                    vendorNumber: 100,
                    modelNumber: 200,
                    serialNumber: 300
                ),
            ]
        )

        let encoded = try JSONEncoder().encode(signature)
        let jsonString = try XCTUnwrap(String(data: encoded, encoding: .utf8))

        // Verify stableID is NOT in the JSON
        XCTAssertFalse(jsonString.contains("stableID"))

        // Verify displays IS in the JSON
        XCTAssertTrue(jsonString.contains("displays"))
    }

    func test_displayConfigurationSignature_roundTrip_emptyDisplays() throws {
        let original = DisplayConfigurationSignature(displays: [])

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: encoded)

        XCTAssertEqual(decoded.displays, [])
        XCTAssertEqual(decoded.stableID, original.stableID)
    }

    func test_displayConfigurationSignature_roundTrip_multipleDisplays() throws {
        let displays = [
            DisplaySignature(
                uuidString: "UUID-1",
                vendorNumber: 1,
                modelNumber: 1,
                serialNumber: 1,
                widthPx: 1920,
                heightPx: 1080,
                isMain: true,
                localizedName: "Main"
            ),
            DisplaySignature(
                uuidString: "UUID-2",
                vendorNumber: 2,
                modelNumber: 2,
                serialNumber: 2,
                widthPx: 2560,
                heightPx: 1440,
                isMain: false,
                localizedName: "Secondary"
            ),
            DisplaySignature(
                uuidString: "UUID-3",
                vendorNumber: 3,
                modelNumber: 3,
                serialNumber: 3,
                widthPx: 3840,
                heightPx: 2160,
                isMain: false,
                localizedName: "Tertiary"
            ),
        ]

        let original = DisplayConfigurationSignature(displays: displays)

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: encoded)

        XCTAssertEqual(decoded.displays.count, 3)
        XCTAssertEqual(decoded.stableID, original.stableID)

        // Verify all displays are preserved with their attributes
        for (index, originalDisplay) in original.displays.enumerated() {
            XCTAssertEqual(decoded.displays[index], originalDisplay)
        }
    }

    func test_displayConfigurationSignature_codable_ignoresExtraFields() throws {
        // Simulate a JSON with an extra field (like a stale stableID that might exist in older files)
        let jsonWithExtraField = """
        {
            "displays": [
                {
                    "uuidString": "UUID-123",
                    "vendorNumber": 100,
                    "modelNumber": 200,
                    "serialNumber": 300,
                    "widthPx": 0,
                    "heightPx": 0,
                    "isMain": false,
                    "localizedName": null
                }
            ],
            "stableID": "ignore-this-old-value"
        }
        """

        let jsonData = try XCTUnwrap(jsonWithExtraField.data(using: .utf8))

        // Should decode successfully, ignoring the extra stableID field
        let decoded = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: jsonData)

        // The decoded stableID should be freshly computed from displays, not from JSON
        XCTAssertNotEqual(decoded.stableID, "ignore-this-old-value")
        XCTAssertEqual(decoded.displays[0].uuidString, "UUID-123")
    }

    func test_displayConfigurationSignature_stableIDNotAffectedByDisplayOrder_afterRoundTrip() throws {
        let displays1 = [
            DisplaySignature(uuidString: "UUID-Z", vendorNumber: 100, modelNumber: 200, serialNumber: 300),
            DisplaySignature(uuidString: "UUID-A", vendorNumber: 111, modelNumber: 222, serialNumber: 333),
        ]

        let displays2 = [
            DisplaySignature(uuidString: "UUID-A", vendorNumber: 111, modelNumber: 222, serialNumber: 333),
            DisplaySignature(uuidString: "UUID-Z", vendorNumber: 100, modelNumber: 200, serialNumber: 300),
        ]

        let sig1 = DisplayConfigurationSignature(displays: displays1)
        let sig2 = DisplayConfigurationSignature(displays: displays2)

        let encoded1 = try JSONEncoder().encode(sig1)
        let encoded2 = try JSONEncoder().encode(sig2)

        let decoded1 = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: encoded1)
        let decoded2 = try JSONDecoder().decode(DisplayConfigurationSignature.self, from: encoded2)

        // Even though the input arrays had different orders, the stableIDs should match
        XCTAssertEqual(decoded1.stableID, decoded2.stableID)
    }

    func test_displaySignature_codable_handlesEdgeCaseCoordinates() throws {
        let original = DisplaySignature(
            uuidString: "UUID-EDGE",
            vendorNumber: 0,
            modelNumber: 0,
            serialNumber: 0,
            widthPx: 0,
            heightPx: 0,
            isMain: false,
            localizedName: nil
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplaySignature.self, from: encoded)

        XCTAssertEqual(decoded.widthPx, 0)
        XCTAssertEqual(decoded.heightPx, 0)
        XCTAssertEqual(decoded, original)
    }

    func test_displaySignature_codable_handlesLargeCoordinates() throws {
        let original = DisplaySignature(
            uuidString: "UUID-LARGE",
            vendorNumber: UInt32.max,
            modelNumber: UInt32.max - 1,
            serialNumber: UInt32.max - 2,
            widthPx: 7680,
            heightPx: 4320,
            isMain: true,
            localizedName: "Ultra High Resolution"
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplaySignature.self, from: encoded)

        XCTAssertEqual(decoded.vendorNumber, UInt32.max)
        XCTAssertEqual(decoded.modelNumber, UInt32.max - 1)
        XCTAssertEqual(decoded.serialNumber, UInt32.max - 2)
        XCTAssertEqual(decoded.widthPx, 7680)
        XCTAssertEqual(decoded.heightPx, 4320)
        XCTAssertEqual(decoded, original)
    }
}
