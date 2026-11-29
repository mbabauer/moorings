import ApplicationServices

/// One resolved association between a saved `WindowRule` and the live
/// `AXUIElement` window it governs.
struct WindowRuleMatch: Equatable {
    let rule: WindowRule
    let window: AXUIElement
}
