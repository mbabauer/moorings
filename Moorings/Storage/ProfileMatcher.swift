import Foundation

/// Default `ProfileMatching` implementation.
///
/// **Exact tier.** `signature.stableID == profile.signature.stableID`.
/// `DisplayConfigurationSignature.stableID` is already a hash of every
/// display's `{uuidString, vendorNumber, modelNumber, serialNumber}`, sorted
/// by UUID string — so this tier is insensitive to display arrangement
/// order and to `widthPx`/`heightPx`/`isMain` (those describe the current
/// display *mode*, not identity) purely by construction.
///
/// **Fuzzy tier.** Only evaluated when the exact tier finds zero candidates.
/// Fuzzy matching was specified as "ignore resolution, allow
/// HiDPI variants" — concretely, comparing displays by
/// `{uuid, vendor, model, serial}` while ignoring width/height/isMain. But
/// `stableID` already ignores resolution/isMain (see above), so a fuzzy tier
/// defined that same way would be mathematically identical to the exact
/// tier — no genuine second tier would exist, just false precision. Instead,
/// this fuzzy tier compares only `{vendorNumber, modelNumber, serialNumber}`
/// — deliberately excluding `uuidString`. That is a real, strictly weaker
/// equality than the exact tier, and it is directly motivated by AGENTS.md's
/// own caveat: "`CGDisplayCreateUUIDFromDisplayID` stability is
/// community-established, not Apple-guaranteed — design defensively." If a
/// display's derived UUID ever changes (OS update, GPU driver change) while
/// its vendor/model/serial persist, this tier still recognizes the profile
/// as governing the same physical hardware set.
///
/// Both tiers compare the per-display identity keys as a multiset (sorted
/// array), independent of order. A plain `Set` would collapse identical
/// displays (serial is often 0), so two identical monitors would wrongly
/// match a profile with one. Order does not matter: two profiles with the same displays connected in a
/// different arrangement match identically.
final class ProfileMatcher: ProfileMatching {
    /// In-memory only — see `recordOverride`'s doc comment. Persisting
    /// overrides across launches is a concern for a future settings UI,
    /// once one exists to write them.
    private var overriddenProfileIDsByStableID: [String: UUID] = [:]

    func match(signature: DisplayConfigurationSignature, against profiles: [DisplayConfigProfile]) -> ProfileMatch {
        if let overridden = resolveOverride(for: signature, in: profiles) {
            return .matched(overridden)
        }

        let exactCandidates = profiles.filter { $0.signature.stableID == signature.stableID }
        if let resolved = resolve(candidates: exactCandidates) {
            return resolved
        }

        let liveFuzzyKey = Self.fuzzyKey(for: signature)
        let fuzzyCandidates = profiles.filter { Self.fuzzyKey(for: $0.signature) == liveFuzzyKey }
        if let resolved = resolve(candidates: fuzzyCandidates) {
            return resolved
        }

        return .noMatch
    }

    func recordOverride(profileID: UUID, for signature: DisplayConfigurationSignature) {
        overriddenProfileIDsByStableID[signature.stableID] = profileID
    }

    private func resolveOverride(
        for signature: DisplayConfigurationSignature,
        in profiles: [DisplayConfigProfile]
    ) -> DisplayConfigProfile? {
        guard let overriddenID = overriddenProfileIDsByStableID[signature.stableID] else { return nil }
        return profiles.first { $0.id == overriddenID }
    }

    /// `candidates.isEmpty` returns `nil` (meaning "no verdict at this
    /// tier, try the next one"), not `.noMatch` — only the caller's final
    /// fallthrough (after every tier has been tried) is allowed to return
    /// `.noMatch`.
    private func resolve(candidates: [DisplayConfigProfile]) -> ProfileMatch? {
        switch candidates.count {
        case 0: nil
        case 1: .matched(candidates[0])
        default: .ambiguous(candidates)
        }
    }

    private static func fuzzyKey(for signature: DisplayConfigurationSignature) -> [VendorModelSerialKey] {
        signature.displays.map(VendorModelSerialKey.init).sorted()
    }

    /// Vendor/model/serial only — see the type-level doc comment for why
    /// `uuidString` is deliberately excluded from this tier.
    private struct VendorModelSerialKey: Hashable, Comparable {
        let vendorNumber: UInt32
        let modelNumber: UInt32
        let serialNumber: UInt32

        static func < (lhs: Self, rhs: Self) -> Bool {
            (lhs.vendorNumber, lhs.modelNumber, lhs.serialNumber)
                < (rhs.vendorNumber, rhs.modelNumber, rhs.serialNumber)
        }

        init(_ display: DisplaySignature) {
            vendorNumber = display.vendorNumber
            modelNumber = display.modelNumber
            serialNumber = display.serialNumber
        }
    }
}
