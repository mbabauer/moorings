import AppKit

/// Real `RunningApplicationProviding` implementation backed by
/// `NSRunningApplication`/`NSWorkspace`.
struct WorkspaceRunningApplicationProvider: RunningApplicationProviding {
    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningApplicationDescriptor] {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).map(Self.descriptor)
    }

    func allRunningApplications() -> [RunningApplicationDescriptor] {
        NSWorkspace.shared.runningApplications.map(Self.descriptor)
    }

    private static func descriptor(from app: NSRunningApplication) -> RunningApplicationDescriptor {
        RunningApplicationDescriptor(
            bundleIdentifier: app.bundleIdentifier,
            processIdentifier: app.processIdentifier,
            isRegularApp: app.activationPolicy == .regular,
            isHidden: app.isHidden
        )
    }
}
