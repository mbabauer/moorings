import AppKit

/// Real `ApplicationLaunching` implementation backed by
/// `NSWorkspace`/Launch Services.
struct WorkspaceApplicationLauncher: ApplicationLaunching {
    func urlForApplication(withBundleIdentifier bundleIdentifier: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
    }

    func openApplication(at url: URL, completion: @escaping @Sendable (Error?) -> Void) {
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            completion(error)
        }
    }
}
