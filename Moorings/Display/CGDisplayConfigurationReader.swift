import AppKit
import ColorSync
import CoreGraphics
import os

/// Real `DisplayConfigurationReading` implementation backed by
/// CoreGraphics's active display list. `CGDisplayCreateUUIDFromDisplayID`
/// lives in the ColorSync framework despite its `CG`-prefixed name.
struct CGDisplayConfigurationReader: DisplayConfigurationReading {
    private static let maxDisplays: UInt32 = 32

    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "CGDisplayConfigurationReader")

    func currentDisplaySignatures() -> [DisplaySignature] {
        var displayCount: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return []
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(min(displayCount, Self.maxDisplays)))
        guard CGGetActiveDisplayList(UInt32(displayIDs.count), &displayIDs, &displayCount) == .success else {
            return []
        }

        return displayIDs.compactMap(signature(for:))
    }

    /// Virtual-display detection (AirPlay/Sidecar/DisplayLink) is deferred —
    /// see `DisplaySignature` for why no vendor/model heuristic is used here
    /// yet.
    private func signature(for displayID: CGDirectDisplayID) -> DisplaySignature? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {
            // CGDisplayCreateUUIDFromDisplayID's stability is
            // community-established, not Apple-guaranteed (AGENTS.md) — log
            // rather than silently dropping this display so a flaky
            // resolution is diagnosable instead of just "a display vanished".
            logger
                .error(
                    """
                    Failed to resolve CGDisplayCreateUUIDFromDisplayID for displayID \
                    \(displayID); dropping this display from the signature list.
                    """
                )
            return nil
        }
        let uuidString = CFUUIDCreateString(nil, uuid) as String? ?? "unknown-uuid"

        return DisplaySignature(
            uuidString: uuidString,
            vendorNumber: CGDisplayVendorNumber(displayID),
            modelNumber: CGDisplayModelNumber(displayID),
            serialNumber: CGDisplaySerialNumber(displayID),
            widthPx: Int(CGDisplayPixelsWide(displayID)),
            heightPx: Int(CGDisplayPixelsHigh(displayID)),
            isMain: CGDisplayIsMain(displayID) != 0,
            localizedName: localizedName(for: displayID)
        )
    }

    /// `NSScreen` and `CGDirectDisplayID` are correlated via the
    /// `"NSScreenNumber"` device-description key — this is the standard,
    /// documented way to map between the two (there is no direct
    /// `CGDisplayCreateNSScreen`-style API).
    private func localizedName(for displayID: CGDirectDisplayID) -> String? {
        let screenNumberKey = NSDeviceDescriptionKey("NSScreenNumber")
        return NSScreen.screens.first { screen in
            (screen.deviceDescription[screenNumberKey] as? NSNumber)?.uint32Value == displayID
        }?.localizedName
    }
}
