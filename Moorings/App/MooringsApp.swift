import SwiftUI

/// Menu-bar-only entry point (`LSUIElement = true` — no Dock icon, no app
/// switcher entry). The menu drives setup mode and restore through
/// `MenuBarViewModel`; Accessibility permission is requested only from there.
@main
struct MooringsApp: App {
    /// Built and started exactly once. A static wrapped by the StateObject keeps
    /// SwiftUI from ever composing a second graph (two display monitors, two
    /// setup sessions), and touching it in `init` starts monitoring and the
    /// launch restore at launch rather than when the menu is first opened.
    @MainActor private static let sharedViewModel = makeStartedViewModel()

    @StateObject private var menuBarViewModel = MooringsApp.sharedViewModel

    init() {
        _ = Self.sharedViewModel
    }

    /// The unit-test bundle uses this app as its host, so every test run
    /// launches it; starting there would poll AX and register a display
    /// callback, and automatic restores would move real windows.
    private static var isHostingUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    var body: some Scene {
        MenuBarExtra("Moorings", systemImage: "square.stack.3d.up") {
            MenuBarRootView(model: menuBarViewModel)
        }
        .menuBarExtraStyle(.menu)
    }

    @MainActor
    private static func makeStartedViewModel() -> MenuBarViewModel {
        let model = AppComposition.makeMenuBarViewModel(restoresAutomatically: !isHostingUnitTests)
        if !isHostingUnitTests {
            model.start()
        }
        return model
    }
}
