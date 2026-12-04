enum LoginItemStatus: Equatable {
    case disabled
    case enabled
    /// Registered, but macOS won't launch it until the user allows it in
    /// System Settings › General › Login Items.
    case requiresApproval
}

/// The system's record of whether Moorings opens at login. There is no stored
/// preference: the user can change this in System Settings at any time.
@MainActor
protocol LoginItemManaging {
    var status: LoginItemStatus { get }

    func register() throws
    func unregister() throws
    func openSystemSettings()
}
