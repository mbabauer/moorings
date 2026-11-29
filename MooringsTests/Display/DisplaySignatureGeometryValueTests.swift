import XCTest
@testable import Moorings

final class DisplaySignatureGeometryValueTests: XCTestCase {
    func test_signature_zeroGeometry() {
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 0,
            heightPx: 0,
            isMain: false,
            localizedName: nil
        )

        XCTAssertEqual(sig.widthPx, 0)
        XCTAssertEqual(sig.heightPx, 0)
    }

    func test_signature_defaultGeometryValues() {
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30
        )

        XCTAssertEqual(sig.widthPx, 0)
        XCTAssertEqual(sig.heightPx, 0)
        XCTAssertFalse(sig.isMain)
        XCTAssertNil(sig.localizedName)
    }

    func test_signature_largeGeometryValues() {
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 7680,
            heightPx: 4320,
            isMain: false,
            localizedName: nil
        )

        XCTAssertEqual(sig.widthPx, 7680)
        XCTAssertEqual(sig.heightPx, 4320)
    }

    func test_signature_descriptionIncludesGeometry() {
        let sig = DisplaySignature(
            uuidString: "UUID-TEST",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true,
            localizedName: "Test Monitor"
        )

        let description = sig.description
        XCTAssertTrue(description.contains("1920x1080"))
        XCTAssertTrue(description.contains("isMain=true"))
        XCTAssertTrue(description.contains("Test Monitor"))
    }

    func test_signature_descriptionHandlesNilLocalizedName() {
        let sig = DisplaySignature(
            uuidString: "UUID-TEST",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let description = sig.description
        XCTAssertTrue(description.contains("unknown"))
    }
}
