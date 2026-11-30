import Foundation

/// Raw `UserDefaults` key strings for the app's small set of lightweight,
/// frequently-read preferences. Deliberately a small, fixed set of concrete
/// keys, not a generic key-value wrapper — per AGENTS.md, no premature
/// abstraction. The full profile graph (displays, window rules) is never
/// stored here; see `ProfileStoring`/`FileProfileStore` for that.
///
/// SwiftUI views may use these directly with `@AppStorage`, e.g.
/// `@AppStorage(AppPreferenceKey.onboardingComplete) var onboardingComplete = false`.
/// `AppPreferences` below exists for non-`View` call sites (services,
/// controllers) that need the same values without a View context.
enum AppPreferenceKey {
    static let activeProfileID = "activeProfileID"
    static let overlayColorHexStateA = "overlayColorHexStateA"
    static let overlayColorHexStateB = "overlayColorHexStateB"
    static let overlayColorHexStateC = "overlayColorHexStateC"
    static let pollingEnabled = "pollingEnabled"
    static let pollingFrequencyHz = "pollingFrequencyHz"
    static let launchAtLoginEnabled = "launchAtLoginEnabled"
    static let restoreOnLaunchEnabled = "restoreOnLaunchEnabled"
    static let onboardingComplete = "onboardingComplete"
}

/// Typed read/write access over `AppPreferenceKey`'s raw `UserDefaults`
/// keys. Colors are split into the three overlay states (A/B/C — see
/// AGENTS.md's overlay state definitions) rather than one shared "overlay
/// color", since the whole point of the overlay feature is that each state
/// renders a distinct color.
struct AppPreferences {
    private let defaults: UserDefaults

    /// Injectable so tests can pass an isolated `UserDefaults(suiteName:)`
    /// instance instead of polluting the shared `.standard` domain.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var activeProfileID: UUID? {
        get { defaults.string(forKey: AppPreferenceKey.activeProfileID).flatMap(UUID.init(uuidString:)) }
        set { defaults.set(newValue?.uuidString, forKey: AppPreferenceKey.activeProfileID) }
    }

    var overlayColorHexStateA: String {
        get { defaults.string(forKey: AppPreferenceKey.overlayColorHexStateA) ?? Self.defaultOverlayColorHexStateA }
        set { defaults.set(newValue, forKey: AppPreferenceKey.overlayColorHexStateA) }
    }

    var overlayColorHexStateB: String {
        get { defaults.string(forKey: AppPreferenceKey.overlayColorHexStateB) ?? Self.defaultOverlayColorHexStateB }
        set { defaults.set(newValue, forKey: AppPreferenceKey.overlayColorHexStateB) }
    }

    var overlayColorHexStateC: String {
        get { defaults.string(forKey: AppPreferenceKey.overlayColorHexStateC) ?? Self.defaultOverlayColorHexStateC }
        set { defaults.set(newValue, forKey: AppPreferenceKey.overlayColorHexStateC) }
    }

    var pollingEnabled: Bool {
        get { defaults.object(forKey: AppPreferenceKey.pollingEnabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: AppPreferenceKey.pollingEnabled) }
    }

    var pollingFrequencyHz: Double {
        get {
            // `double(forKey:)` returns 0 for a missing key, so a
            // legitimately-stored 0 is indistinguishable from "never set"
            // here and falls back to the default. Harmless today since
            // `pollingEnabled` is the real on/off switch, but this getter
            // cannot be relied on to preserve an explicitly-stored 0.
            let stored = defaults.double(forKey: AppPreferenceKey.pollingFrequencyHz)
            return stored > 0 ? stored : Self.defaultPollingFrequencyHz
        }
        set { defaults.set(newValue, forKey: AppPreferenceKey.pollingFrequencyHz) }
    }

    var launchAtLoginEnabled: Bool {
        get { defaults.object(forKey: AppPreferenceKey.launchAtLoginEnabled) as? Bool ?? false }
        set { defaults.set(newValue, forKey: AppPreferenceKey.launchAtLoginEnabled) }
    }

    /// Whether Moorings restores the saved layout when it starts. Defaults to
    /// on, the behavior before the setting existed. Display-change restores
    /// and "Restore Windows Now" ignore it.
    var restoreOnLaunchEnabled: Bool {
        get { defaults.object(forKey: AppPreferenceKey.restoreOnLaunchEnabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: AppPreferenceKey.restoreOnLaunchEnabled) }
    }

    var onboardingComplete: Bool {
        get { defaults.bool(forKey: AppPreferenceKey.onboardingComplete) }
        set { defaults.set(newValue, forKey: AppPreferenceKey.onboardingComplete) }
    }

    /// State A = amber (present but not locked).
    static let defaultOverlayColorHexStateA = "#FFA500"
    /// State B = red (should be running but window not placed yet).
    static let defaultOverlayColorHexStateB = "#FF3B30"
    /// State C = green (correctly placed).
    static let defaultOverlayColorHexStateC = "#34C759"
    static let defaultPollingFrequencyHz: Double = 30
}
