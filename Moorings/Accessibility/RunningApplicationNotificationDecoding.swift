import Foundation

/// Extracts a `RunningApplicationDescriptor` from an
/// `NSWorkspace.didLaunchApplicationNotification`/
/// `didTerminateApplicationNotification` `Notification`. Kept as its own
/// protocol boundary — separate from `RunningApplicationProviding` — so
/// `AppWindowRegistry`'s notification-driven update logic can be unit
/// tested by posting a bare `Notification` and injecting a fake decoder
/// that returns fabricated descriptors, without needing a real
/// `NSRunningApplication` instance (which cannot be constructed in tests).
protocol RunningApplicationNotificationDecoding {
    func descriptor(from notification: Notification) -> RunningApplicationDescriptor?
}
