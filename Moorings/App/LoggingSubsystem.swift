import Foundation

/// Shared `os.Logger` subsystem identifier so every category string in the
/// app stays in sync with `PRODUCT_BUNDLE_IDENTIFIER` in project.yml without
/// repeating the literal everywhere. Derived from `Bundle.main.bundleIdentifier`
/// rather than hardcoded, so this can't silently drift from whatever
/// `PRODUCT_BUNDLE_IDENTIFIER` is actually set to. The literal fallback is
/// only reachable if `Bundle.main.bundleIdentifier` is nil, which shouldn't
/// happen in a real, properly-configured app bundle — it exists purely to
/// avoid a force-unwrap, not as an expected runtime path.
enum LoggingSubsystem {
    static let bundleIdentifier = Bundle.main.bundleIdentifier ?? "com.moorings.app"
}
