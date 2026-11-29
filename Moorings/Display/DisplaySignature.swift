import Foundation

/// Composite, non-transient display identity: `CGDisplayCreateUUIDFromDisplayID`
/// plus vendor/model/serial. `widthPx`/`heightPx`/`isMain` are carried
/// alongside for UI/logging/display-mode purposes only — they are
/// explicitly excluded from `DisplayConfigurationSignature`'s canonical
/// encoding / stable ID computation (see that type's `canonicalEncoding(for:)`
/// doc comment for the full rationale). Per AGENTS.md, `CGDirectDisplayID`
/// alone must never be persisted as a key — it resets across
/// reboots/reconfigurations.
///
/// Virtual-display detection (AirPlay/Sidecar/DisplayLink) is
/// deliberately not implemented here. We researched a rumored vendor-ID
/// sentinel (`0x1552`) and Apple's `kDisplayVendorIDUnknown` /
/// `kDisplayProductIDGeneric` constants and found neither is a confirmed,
/// documented signal for "this display is virtual" — shipping a heuristic on
/// unverified data would misclassify real hardware. Revisit once we can test
/// against real Sidecar/AirPlay/DisplayLink sessions.
struct DisplaySignature: Equatable, Codable {
    let uuidString: String
    let vendorNumber: UInt32
    let modelNumber: UInt32
    let serialNumber: UInt32
    let widthPx: Int
    let heightPx: Int
    let isMain: Bool

    /// Human-readable label from `NSScreen.localizedName`, for UI display
    /// only. Deliberately excluded from `DisplayConfigurationSignature`'s
    /// canonical encoding / stable ID: Apple does not guarantee this string
    /// is stable across OS versions or even across launches, so it must
    /// never be used to identify a display persistently.
    let localizedName: String?

    /// Defaults on the geometry/label fields exist purely so call sites that
    /// only care about identity (uuid/vendor/model/serial) — e.g. unit
    /// tests — don't need to fabricate irrelevant pixel dimensions.
    /// `CGDisplayConfigurationReader`, the only production call site,
    /// always supplies every field explicitly.
    init(
        uuidString: String,
        vendorNumber: UInt32,
        modelNumber: UInt32,
        serialNumber: UInt32,
        widthPx: Int = 0,
        heightPx: Int = 0,
        isMain: Bool = false,
        localizedName: String? = nil
    ) {
        self.uuidString = uuidString
        self.vendorNumber = vendorNumber
        self.modelNumber = modelNumber
        self.serialNumber = serialNumber
        self.widthPx = widthPx
        self.heightPx = heightPx
        self.isMain = isMain
        self.localizedName = localizedName
    }
}

extension DisplaySignature: CustomStringConvertible {
    var description: String {
        "uuid=\(uuidString) vendor=\(vendorNumber) model=\(modelNumber) serial=\(serialNumber) " +
            "size=\(widthPx)x\(heightPx) isMain=\(isMain) name=\(localizedName ?? "unknown")"
    }
}
