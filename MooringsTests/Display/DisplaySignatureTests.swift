import XCTest
@testable import Moorings

final class DisplaySignatureTests: XCTestCase {
    func test_signature_equalsWhenAllComponentsAreIdentical() {
        let sig1 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )

        XCTAssertEqual(sig1, sig2)
    }

    func test_signature_notEqualsWhenUUIDDiffers() {
        let sig1 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: "XYZ789",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_notEqualsWhenVendorDiffers() {
        let sig1 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 99,
            modelNumber: 20,
            serialNumber: 30
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_notEqualsWhenModelDiffers() {
        let sig1 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 99,
            serialNumber: 30
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_notEqualsWhenSerialDiffers() {
        let sig1 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: "ABC123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 99
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_descriptionFormatsAllComponents() {
        let sig = DisplaySignature(
            uuidString: "550e8400-e29b-41d4-a716-446655440000",
            vendorNumber: 1234,
            modelNumber: 5678,
            serialNumber: 9999
        )

        let description = sig.description
        XCTAssertTrue(description.contains("550e8400-e29b-41d4-a716-446655440000"))
        XCTAssertTrue(description.contains("1234"))
        XCTAssertTrue(description.contains("5678"))
        XCTAssertTrue(description.contains("9999"))
    }

    func test_signature_descriptionIncludesLabels() {
        let sig = DisplaySignature(
            uuidString: "TEST-UUID",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )

        let description = sig.description
        XCTAssertTrue(description.contains("uuid="))
        XCTAssertTrue(description.contains("vendor="))
        XCTAssertTrue(description.contains("model="))
        XCTAssertTrue(description.contains("serial="))
    }

    func test_signature_zeroValues() {
        let sig = DisplaySignature(
            uuidString: "UUID-000",
            vendorNumber: 0,
            modelNumber: 0,
            serialNumber: 0
        )

        XCTAssertEqual(sig.vendorNumber, 0)
        XCTAssertEqual(sig.modelNumber, 0)
        XCTAssertEqual(sig.serialNumber, 0)
    }

    func test_signature_maxUIntValues() {
        let sig = DisplaySignature(
            uuidString: "UUID-MAX",
            vendorNumber: UInt32.max,
            modelNumber: UInt32.max,
            serialNumber: UInt32.max
        )

        XCTAssertEqual(sig.vendorNumber, UInt32.max)
        XCTAssertEqual(sig.modelNumber, UInt32.max)
        XCTAssertEqual(sig.serialNumber, UInt32.max)
    }

    func test_signature_emptyUUIDString() {
        let sig1 = DisplaySignature(
            uuidString: "",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: "",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )

        XCTAssertEqual(sig1, sig2)
    }

    func test_signature_longUUIDString() {
        let longUUID = String(repeating: "x", count: 1000)
        let sig1 = DisplaySignature(
            uuidString: longUUID,
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )
        let sig2 = DisplaySignature(
            uuidString: longUUID,
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )

        XCTAssertEqual(sig1, sig2)
    }
}
