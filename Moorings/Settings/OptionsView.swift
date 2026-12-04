import SwiftUI

/// Contents of the Options window. Changes apply immediately: preferences bind
/// straight to their `UserDefaults` key, so readers such as `AppPreferences`
/// see them at once, and the login item lives in the system, not in defaults.
struct OptionsView: View {
    @ObservedObject var loginItem: LoginItemModel
    @AppStorage(AppPreferenceKey.restoreOnLaunchEnabled) private var restoreOnLaunch = true

    var body: some View {
        Form {
            startupSection
            Section {
                Toggle("Restore windows when Moorings starts", isOn: $restoreOnLaunch)
                Text("Moves locked windows back to their saved places at launch. "
                    + "Display changes and Restore Windows Now work either way.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Restore")
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        // The user may be coming back from changing this in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
    }

    private var startupSection: some View {
        Section {
            Toggle("Start Moorings when you log in", isOn: Binding(
                get: { loginItem.isOn },
                set: { loginItem.setEnabled($0) }
            ))
            if loginItem.status == .requiresApproval {
                Text("macOS needs your approval before it will start Moorings at login.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if loginItem.didFail {
                Text("Couldn't change this setting. Try Login Items in System Settings.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if loginItem.status == .requiresApproval || loginItem.didFail {
                Button("Open Login Items Settings…") {
                    loginItem.openSystemSettings()
                }
            }
        } header: {
            Text("Startup")
        }
    }
}
