import AppKit
import SwiftUI

/// Owns the single Options window. AppKit rather than a SwiftUI `Window`
/// scene: a scene can open by itself at launch, and opening the stock
/// Settings scene from a menu-bar extra on macOS 13 needs a private selector.
@MainActor
final class OptionsWindowController {
    private let loginItem: LoginItemManaging
    /// Lazy because creating it queries the system, which app launch and the
    /// unit-test host shouldn't do.
    private lazy var loginItemModel = LoginItemModel(loginItem: loginItem)
    private var window: NSWindow?

    init(loginItem: LoginItemManaging) {
        self.loginItem = loginItem
    }

    /// Reuses the window once created. Moorings is a menu-bar-only app that is
    /// never active on its own, so it is activated first or the window would
    /// open behind whatever app is in front.
    func show() {
        loginItemModel.refresh()
        let window = window ?? makeWindow()
        self.window = window
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let content = NSHostingController(rootView: OptionsView(loginItem: loginItemModel))
        // The window follows the content as login-item notes come and go.
        content.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: content)
        window.title = "Moorings Options"
        window.styleMask = [.titled, .closable]
        // Closing only hides it, so the next show() reuses this window.
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
