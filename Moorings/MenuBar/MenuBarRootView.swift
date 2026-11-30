import SwiftUI

/// The menu-bar menu: Accessibility status, setup mode, restore, options, and quit.
/// State and actions live in `MenuBarViewModel`.
struct MenuBarRootView: View {
    @ObservedObject var model: MenuBarViewModel

    var body: some View {
        if let statusText = model.accessibilityStatusText {
            Text(statusText)
                .disabled(true)
            Button("Open Accessibility Settings…") {
                model.requestAccessibility()
            }
            Divider()
        }

        Button(model.setupButtonTitle) {
            model.toggleSetup()
        }
        .disabled(!model.canUseAccessibility && !model.isSetupActive)

        Button("Restore Windows Now") {
            model.restoreNow()
        }
        .disabled(!model.canUseAccessibility || model.isSetupActive)

        if let message = model.statusMessage {
            Divider()
            Text(message)
                .disabled(true)
        }

        Divider()

        Button("Options…") {
            model.openOptions()
        }
        .keyboardShortcut(",")

        Button("Quit Moorings") {
            model.quit()
        }
        .keyboardShortcut("q")
    }
}
