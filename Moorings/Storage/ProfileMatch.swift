/// Result of attempting to match a live `DisplayConfigurationSignature`
/// against every saved `DisplayConfigProfile`. See `ProfileMatcher` for how
/// the two match tiers (exact / fuzzy) are defined.
enum ProfileMatch: Equatable {
    /// Exactly one profile matches — either an exact `stableID` match, or,
    /// when no exact match exists, exactly one fuzzy match.
    case matched(DisplayConfigProfile)

    /// More than one saved profile is a plausible match for the live
    /// signature (at whichever tier resolved first). Deliberately not
    /// auto-resolved: callers (menu bar, onboarding, Settings UI) must
    /// prompt the user to disambiguate rather than silently guessing which
    /// profile to restore.
    case ambiguous([DisplayConfigProfile])

    /// No saved profile — exact or fuzzy — matches the live display set.
    case noMatch
}
