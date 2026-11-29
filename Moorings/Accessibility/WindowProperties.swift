/// The AX attributes of a window needed to decide whether it is a visible,
/// standard window.
struct WindowProperties: Equatable {
    let subrole: String?
    let isMinimized: Bool
    let title: String?
    /// AX global coordinates: origin at the top-left of the main display, y grows downward.
    let frame: WindowFrame
}
