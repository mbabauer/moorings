/// Abstracts running-app lookup so `AppWindowRegistry` can be unit tested
/// against fabricated `RunningApplicationDescriptor` values instead of real
/// `NSRunningApplication` instances (which cannot be constructed in tests).
protocol RunningApplicationProviding {
    /// Bundle-ID lookup — mirrors
    /// `NSRunningApplication.runningApplications(withBundleIdentifier:)`,
    /// the primary path `AppWindowRegistry` uses to populate its map for a
    /// tracked bundle identifier.
    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningApplicationDescriptor]

    /// General running-app listing, for callers that need to discover
    /// candidates rather than look up one known bundle identifier (e.g. a
    /// future Settings/profile-editor "pick an app" UI).
    func allRunningApplications() -> [RunningApplicationDescriptor]
}
