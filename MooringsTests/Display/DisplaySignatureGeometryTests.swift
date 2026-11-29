import XCTest
@testable import Moorings

final class DisplaySignatureGeometryTests: XCTestCase {
    // MARK: - Geometry and UI Fields Tests

    func test_signature_widthPxRoundTrip() {
        let widthPx = 2560
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: widthPx,
            heightPx: 1440,
            isMain: false,
            localizedName: nil
        )

        XCTAssertEqual(sig.widthPx, widthPx)
    }

    func test_signature_heightPxRoundTrip() {
        let heightPx = 1440
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 2560,
            heightPx: heightPx,
            isMain: false,
            localizedName: nil
        )

        XCTAssertEqual(sig.heightPx, heightPx)
    }

    func test_signature_isMainRoundTrip() {
        let sig1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let sig2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true,
            localizedName: nil
        )

        XCTAssertFalse(sig1.isMain)
        XCTAssertTrue(sig2.isMain)
    }

    func test_signature_localizedNameRoundTrip() {
        let name = "Built-in Display"
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: name
        )

        XCTAssertEqual(sig.localizedName, name)
    }

    func test_signature_localizedNameNil() {
        let sig = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        XCTAssertNil(sig.localizedName)
    }

    func test_signature_geometryParticipatesInEquality() {
        let sig1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let sig2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        XCTAssertEqual(sig1, sig2)
    }

    func test_signature_differentWidthMakesNotEqual() {
        let sig1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let sig2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 2560,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_differentHeightMakesNotEqual() {
        let sig1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let sig2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1440,
            isMain: false,
            localizedName: nil
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_differentIsMainMakesNotEqual() {
        let sig1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: nil
        )

        let sig2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true,
            localizedName: nil
        )

        XCTAssertNotEqual(sig1, sig2)
    }

    func test_signature_differentLocalizedNameMakesNotEqual() {
        let sig1 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: "Monitor A"
        )

        let sig2 = DisplaySignature(
            uuidString: "UUID-123",
            vendorNumber: 10,
            modelNumber: 20,
            serialNumber: 30,
            widthPx: 1920,
            heightPx: 1080,
            isMain: false,
            localizedName: "Monitor B"
        )

        XCTAssertNotEqual(sig1, sig2)
    }
}
