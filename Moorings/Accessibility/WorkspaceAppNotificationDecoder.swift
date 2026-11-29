import AppKit

/// Real `RunningApplicationNotificationDecoding` implementation, reading
/// the `NSRunningApplication` that `NSWorkspace` attaches to launch/
/// terminate notifications under `NSWorkspace.applicationUserInfoKey`.
struct WorkspaceAppNotificationDecoder: RunningApplicationNotificationDecoding {
    func descriptor(from notification: Notification) -> RunningApplicationDescriptor? {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return nil
        }
        return RunningApplicationDescriptor(
            bundleIdentifier: app.bundleIdentifier,
            processIdentifier: app.processIdentifier,
            isRegularApp: app.activationPolicy == .regular,
            isHidden: app.isHidden
        )
    }
}
