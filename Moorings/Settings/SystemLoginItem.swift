import ServiceManagement

/// Registers the running copy of Moorings.app as a login item.
struct SystemLoginItem: LoginItemManaging {
    var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        // `.notFound` is also reported for an app that was never registered.
        case .notRegistered, .notFound: .disabled
        @unknown default: .disabled
        }
    }

    func register() throws {
        try SMAppService.mainApp.register()
    }

    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
