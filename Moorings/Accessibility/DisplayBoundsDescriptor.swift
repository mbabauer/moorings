import CoreGraphics

/// One physical display's bounds (global AX/CG coordinate space) plus its
/// stable UUID. Used only transiently at runtime — to convert between
/// absolute `WindowFrame`s and `DisplayRelativeFrame` storage — and never
/// persisted itself; `DisplaySignature` remains the persisted
/// display-identity type. Kept as its own small type rather than reusing
/// `DisplaySignature` because `DisplaySignature` intentionally omits
/// `CGDisplayBounds`'s origin (only pixel width/height), which is exactly
/// what this conversion needs.
struct DisplayBoundsDescriptor: Equatable {
    let uuidString: String
    let bounds: CGRect
}

/// Abstracts reading current display bounds so
/// `DisplayRelativeFrameConverter`'s call sites can be unit tested without
/// touching CoreGraphics directly.
protocol DisplayBoundsProviding {
    func currentDisplayBounds() -> [DisplayBoundsDescriptor]
}
