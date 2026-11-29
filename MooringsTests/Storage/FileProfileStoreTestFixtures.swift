import XCTest
@testable import Moorings

enum FileProfileStoreFixtures {
    static func complexProfile() throws -> DisplayConfigProfile {
        try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "12345678-1234-1234-1234-123456789012")),
            name: "Developer Setup",
            signature: signature(),
            windowRules: windowRules()
        )
    }

    private static func windowRules() -> [WindowRule] {
        [
            WindowRule(
                bundleIdentifier: "com.apple.Safari",
                matchTitleRegex: ".*GitHub.*",
                targetDisplayUUID: "UUID-EXTERNAL",
                position: CGPoint(x: 100.5, y: 200.5),
                size: CGSize(width: 1920, height: 1080),
                shouldBeRunning: true,
                launchIfMissing: true
            ),
            WindowRule(
                bundleIdentifier: "com.jetbrains.rider",
                matchTitleRegex: nil,
                targetDisplayUUID: "UUID-MAIN",
                position: CGPoint.zero,
                size: CGSize(width: 3840, height: 2160),
                shouldBeRunning: true,
                launchIfMissing: false
            ),
        ]
    }

    private static func signature() -> DisplayConfigurationSignature {
        DisplayConfigurationSignature(
            displays: [
                DisplaySignature(
                    uuidString: "UUID-MAIN",
                    vendorNumber: 4268,
                    modelNumber: 40961,
                    serialNumber: 0,
                    widthPx: 1920,
                    heightPx: 1080,
                    isMain: true,
                    localizedName: "Built-in Display"
                ),
                DisplaySignature(
                    uuidString: "UUID-EXTERNAL",
                    vendorNumber: 1552,
                    modelNumber: 21825,
                    serialNumber: 101,
                    widthPx: 3840,
                    heightPx: 2160,
                    isMain: false,
                    localizedName: "LG UltraFine"
                ),
            ]
        )
    }
}
