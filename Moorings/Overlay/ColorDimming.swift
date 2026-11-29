import CoreGraphics

enum ColorDimming {
    /// Darkens toward black by `fraction` (0 = unchanged, 1 = black), keeping alpha.
    static func dimmed(_ color: CGColor, fraction: CGFloat = 0.5) -> CGColor {
        let scale = 1 - fraction
        guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = color.converted(to: srgb, intent: .defaultIntent, options: nil),
              let components = converted.components, components.count >= 4 else { return color }
        return CGColor(
            colorSpace: srgb,
            components: [components[0] * scale, components[1] * scale, components[2] * scale, components[3]]
        ) ?? color
    }
}
