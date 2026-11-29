/// Small, mockable boundary around profile persistence — the only surface
/// through which the rest of the app reads/writes saved
/// `DisplayConfigProfile`s. See `FileProfileStore` for the real
/// JSON-on-disk implementation.
///
/// **Concurrency contract.** Conforming types are not required to
/// internally serialize concurrent calls. Callers that may invoke
/// `save(profiles:)`/`loadProfiles()` from more than one task must
/// serialize their own access (e.g. via a single actor or queue at the
/// call site) — concurrent `save()` calls can silently lose one caller's
/// write (last-replace-wins; each individual write is still atomic, so
/// this is a lost update, not corruption). If genuine concurrent access
/// becomes a real requirement, converting `FileProfileStore` to an
/// `actor` is the natural fix at that point.
protocol ProfileStoring {
    /// Loads all saved profiles. A missing file returns an empty array (the
    /// expected first-launch state); a corrupt file is recovered from (backed
    /// up, logged) and also returns an empty array. Throws
    /// `ProfileStoreError.unreadable` only when the file exists but cannot be
    /// read, so callers never mistake that for "no profiles" and overwrite it.
    func loadProfiles() throws -> [DisplayConfigProfile]

    /// Atomically persists the full set of profiles, replacing whatever was
    /// previously saved. Throws only for genuine write failures (disk full,
    /// permissions denied) — decode/corruption handling is a
    /// `loadProfiles()` concern, not this method's.
    func save(profiles: [DisplayConfigProfile]) throws
}
