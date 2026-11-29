import CoreGraphics

struct SetupOverlayPalette: Equatable {
    let unlocked: CGColor
    let locked: CGColor

    static func from(preferences: AppPreferences) -> SetupOverlayPalette {
        SetupOverlayPalette(
            unlocked: color(preferences.overlayColorHexStateA, fallback: AppPreferences.defaultOverlayColorHexStateA),
            locked: color(preferences.overlayColorHexStateC, fallback: AppPreferences.defaultOverlayColorHexStateC)
        )
    }

    private static func color(_ hex: String, fallback: String) -> CGColor {
        HexColor.cgColor(from: hex)
            ?? HexColor.cgColor(from: fallback)
            ?? CGColor(gray: 0.5, alpha: 1)
    }
}
