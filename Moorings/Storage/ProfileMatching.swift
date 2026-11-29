import Foundation

/// Pure data matcher: given the live display signature and every saved
/// profile, decides which profile (if any) governs the current display
/// configuration. Operates entirely on already-computed
/// `DisplayConfigurationSignature`/`DisplayConfigProfile` values — no
/// CoreGraphics/AX calls of its own — so conforming types are trivially
/// unit-testable with fabricated data, with zero OS-level mocking required.
protocol ProfileMatching {
    func match(signature: DisplayConfigurationSignature, against profiles: [DisplayConfigProfile]) -> ProfileMatch

    /// Records a manual, user-forced association between a physical display
    /// set (identified by `signature.stableID`) and a specific saved
    /// profile, overriding whatever automatic tiered matching would
    /// otherwise produce for that signature. A future Settings/menu-bar UI
    /// (not built yet) is the only intended caller; only the API surface
    /// exists today.
    func recordOverride(profileID: UUID, for signature: DisplayConfigurationSignature)
}
