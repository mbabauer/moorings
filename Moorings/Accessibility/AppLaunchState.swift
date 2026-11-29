/// Failure reasons surfaced via `MissingAppLauncher.onLaunchStateChanged`
/// when a launch could not be completed. Kept as an explicit enum — never a
/// swallowed error — so callers (a future overlay) can distinguish
/// "app isn't installed", "the launch request itself failed", and
/// "requested launch but the app never actually appeared" from one another.
enum AppLaunchFailureReason: Equatable {
    case applicationURLNotFound
    case openApplicationFailed(String)
    case timedOut
}

/// State-machine values `MissingAppLauncher` reports for a `WindowRule`
/// whose app it is attempting to auto-launch. `.launching` is exactly the
/// window AGENTS.md's overlay "state B" (red/orange = should be running but
/// window isn't placed yet) is meant to render during — this type only
/// reports the state, it does not render anything itself.
enum AppLaunchState: Equatable {
    case launching
    case launched
    case failed(AppLaunchFailureReason)
}
