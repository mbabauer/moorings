import Foundation

/// Abstracts resolving a bundle identifier to a launchable app and
/// requesting its launch, so `MissingAppLauncher` can be unit tested without
/// triggering a real `NSWorkspace` launch.
protocol ApplicationLaunching {
    /// Resolves a bundle identifier to a launchable app URL via Launch
    /// Services, or `nil` if no such app is registered/installed.
    func urlForApplication(withBundleIdentifier bundleIdentifier: String) -> URL?

    /// Requests that macOS launch the app at `url`, mirroring
    /// `NSWorkspace.openApplication(at:configuration:completionHandler:)`'s
    /// completion-handler shape. `completion` receives a non-nil `Error`
    /// only if the launch *request* itself failed (e.g. a damaged app
    /// bundle) — it does not wait for the app to fully start; that is
    /// `MissingAppLauncher`'s job. Marked `@Sendable` because the real
    /// `NSWorkspace.openApplication` completion handler is `@Sendable` and
    /// is not guaranteed to run on the main thread — callers must not
    /// assume main-thread delivery.
    func openApplication(at url: URL, completion: @escaping @Sendable (Error?) -> Void)
}
