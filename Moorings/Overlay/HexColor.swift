import CoreGraphics

enum HexColor {
    /// Parses "#RRGGBB", "RRGGBB" or "#RRGGBBAA"; nil when invalid.
    static func cgColor(from hex: String) -> CGColor? {
        var digits = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits.hasPrefix("#") {
            digits.removeFirst()
        }
        guard digits.count == 6 || digits.count == 8,
              digits.allSatisfy(\.isHexDigit),
              let value = UInt64(digits, radix: 16) else { return nil }
        let hasAlpha = digits.count == 8
        let rgb = hasAlpha ? value >> 8 : value
        let alpha = hasAlpha ? CGFloat(value & 0xFF) / 255 : 1
        return CGColor(
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            components: [
                CGFloat((rgb >> 16) & 0xFF) / 255,
                CGFloat((rgb >> 8) & 0xFF) / 255,
                CGFloat(rgb & 0xFF) / 255,
                alpha,
            ]
        )
    }
}
