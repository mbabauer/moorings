import SwiftUI

/// Contents of the Options window. Each setting binds straight to its
/// `UserDefaults` key, so readers such as `AppPreferences` see a change
/// immediately; nothing here needs to be saved explicitly.
struct OptionsView: View {
    @AppStorage(AppPreferenceKey.restoreOnLaunchEnabled) private var restoreOnLaunch = true

    var body: some View {
        Form {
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
    }
}
