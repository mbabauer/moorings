import CryptoKit
import Foundation

/// Composite signature identifying the entire connected-display set (all
/// monitors at once), used as the persistent profile lookup key.
///
/// A display disappearing/reappearing (cable unplug, clamshell close with an
/// external display attached, sleep/wake) is handled implicitly: it simply
/// changes which `DisplaySignature`s are present, which changes `stableID`.
/// There is no dedicated clamshell code path — `DisplayChangeMonitor`'s
/// normal reconfiguration-callback flow already reflects this correctly, so
/// special-casing "is this a clamshell close" would only add complexity
/// without changing behavior.
struct DisplayConfigurationSignature: Equatable, Codable {
    /// Per-display signatures, sorted by UUID string so that CoreGraphics's
    /// enumeration order (not guaranteed stable across calls) never affects
    /// `stableID`.
    let displays: [DisplaySignature]

    /// Deterministic identifier for this configuration — a SHA256 hex
    /// digest of a canonical string encoding of `displays`.
    ///
    /// This is intentionally NOT derived from Swift's `Hashable`/`Hasher`.
    /// `Hasher`'s seed is randomized per process launch (by design, to
    /// resist hash-flooding attacks), so two runs of the app hashing the
    /// *same* input via `hash(into:)` will produce *different* values.
    /// Because `stableID` is persisted to disk as a profile lookup key, that
    /// randomization would silently invalidate every saved profile the next
    /// time the app launches — a real, easy-to-miss bug class. Building our
    /// own canonical string (fixed field order, sorted displays, explicit
    /// delimiters) and hashing it with SHA256 (CryptoKit) instead gives an
    /// ID that is deterministic across launches, processes, and machines.
    let stableID: String

    init(displays: [DisplaySignature]) {
        let sorted = displays.sorted { $0.uuidString < $1.uuidString }
        self.displays = sorted
        stableID = Self.computeStableID(for: sorted)
    }

    private static func computeStableID(for sortedDisplays: [DisplaySignature]) -> String {
        let canonical = sortedDisplays.map(canonicalEncoding).joined(separator: "|")
        let digest = SHA256.hash(data: Data(canonical.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Field order here is part of the stable, on-disk contract — do not
    /// reorder without a migration plan.
    ///
    /// Only hardware-identity fields participate in the hash, per AGENTS.md:
    /// "Always use `CGDisplayCreateUUIDFromDisplayID` + vendor/model/serial as
    /// the composite profile key." `localizedName` is excluded because Apple
    /// does not guarantee it is stable (see `DisplaySignature.localizedName`).
    /// `widthPx`, `heightPx`, and `isMain` are excluded for a related reason:
    /// they describe the current display *mode*, not the display's identity.
    /// Changing an external 4K/5K monitor's resolution, or dragging the menu
    /// bar to make a different display "main", would otherwise silently
    /// change `stableID` and break a previously-saved profile match — real,
    /// user-triggered, silent breakage of the persisted lookup key.
    private static func canonicalEncoding(for signature: DisplaySignature) -> String {
        [
            signature.uuidString,
            String(signature.vendorNumber),
            String(signature.modelNumber),
            String(signature.serialNumber),
        ].joined(separator: ",")
    }

    // MARK: - Codable

    /// Only `displays` is part of the on-disk representation. `stableID` is
    /// deliberately NOT encoded/decoded directly: it is always recomputed
    /// from `displays` via `init(displays:)` below, so a hand-edited or
    /// stale `profiles.json` can never carry a `stableID` that has drifted
    /// out of sync with its own `displays` array — there is exactly one
    /// source of truth for how `stableID` is derived, enforced at decode
    /// time rather than trusted from the file.
    private enum CodingKeys: String, CodingKey {
        case displays
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedDisplays = try container.decode([DisplaySignature].self, forKey: .displays)
        self.init(displays: decodedDisplays)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(displays, forKey: .displays)
    }
}
