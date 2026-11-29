import ColorSync
import CoreGraphics
import os

/// Real `DisplayBoundsProviding` implementation. Mirrors
/// `CGDisplayConfigurationReader`'s UUID-resolution logic; kept
/// separate rather than shared because that type deliberately never
/// exposes `CGDisplayBounds`/`CGDirectDisplayID` (it only needs the
/// persisted identity, not live geometry) — a shared helper could be
/// factored later if a third call site needs the same pairing.
struct CGDisplayBoundsReader: DisplayBoundsProviding {
    private static let maxDisplays: UInt32 = 32

    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "CGDisplayBoundsReader")

    func currentDisplayBounds() -> [DisplayBoundsDescriptor] {
        var displayCount: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return []
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(min(displayCount, Self.maxDisplays)))
        guard CGGetActiveDisplayList(UInt32(displayIDs.count), &displayIDs, &displayCount) == .success else {
            return []
        }

        return displayIDs.compactMap(descriptor(for:))
    }

    private func descriptor(for displayID: CGDirectDisplayID) -> DisplayBoundsDescriptor? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {
            logger
                .error(
                    """
                    Failed to resolve CGDisplayCreateUUIDFromDisplayID for displayID \
                    \(displayID); dropping this display from bounds lookup.
                    """
                )
            return nil
        }
        let uuidString = CFUUIDCreateString(nil, uuid) as String? ?? "unknown-uuid"
        return DisplayBoundsDescriptor(uuidString: uuidString, bounds: CGDisplayBounds(displayID))
    }
}
