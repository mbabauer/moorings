import Combine
import os

/// State behind the "Start Moorings when you log in" checkbox. Always mirrors
/// what the system reports, so a failed change leaves the checkbox truthful.
@MainActor
final class LoginItemModel: ObservableObject {
    @Published private(set) var status: LoginItemStatus
    /// The last change the user asked for didn't take effect.
    @Published private(set) var didFail = false

    /// Awaiting approval counts as on: Moorings is registered, and turning the
    /// checkbox off is how the user withdraws that.
    var isOn: Bool {
        status != .disabled
    }

    private let loginItem: LoginItemManaging
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "LoginItem")

    init(loginItem: LoginItemManaging) {
        self.loginItem = loginItem
        status = loginItem.status
    }

    /// Call when Options is shown or the user may be returning from System
    /// Settings. Also drops a failure note left from an earlier attempt.
    func refresh() {
        status = loginItem.status
        didFail = false
    }

    func setEnabled(_ enabled: Bool) {
        refresh()
        guard enabled != isOn else { return }
        do {
            if enabled {
                try loginItem.register()
            } else {
                try loginItem.unregister()
            }
        } catch {
            logger.error("Login item change failed: \(String(describing: error), privacy: .public)")
        }
        // Judged by the resulting status, not the error: registering throws when
        // the user has blocked the item, yet leaves it awaiting approval.
        status = loginItem.status
        didFail = isOn != enabled
    }

    func openSystemSettings() {
        loginItem.openSystemSettings()
    }
}
