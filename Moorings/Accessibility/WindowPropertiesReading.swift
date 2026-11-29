import ApplicationServices

protocol WindowPropertiesReading {
    /// The window's properties, or `nil` when they are unreadable
    /// (permission missing, AX error, or position/size unavailable).
    func properties(of window: AXUIElement) -> WindowProperties?
}
