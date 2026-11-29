import CoreGraphics

enum RectRegion {
    /// Pieces are non-overlapping; rects that only touch the cut along an edge are kept whole.
    static func subtracting(_ cut: CGRect, from region: [CGRect]) -> [CGRect] {
        region.flatMap { rect -> [CGRect] in
            let overlap = rect.intersection(cut)
            guard !overlap.isNull, overlap.width > 0, overlap.height > 0 else { return [rect] }
            let pieces = [
                // Full-width bands above and below, then side bands limited to the overlap's height.
                CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: overlap.minY - rect.minY),
                CGRect(x: rect.minX, y: overlap.maxY, width: rect.width, height: rect.maxY - overlap.maxY),
                CGRect(x: rect.minX, y: overlap.minY, width: overlap.minX - rect.minX, height: overlap.height),
                CGRect(x: overlap.maxX, y: overlap.minY, width: rect.maxX - overlap.maxX, height: overlap.height),
            ]
            return pieces.filter { $0.width > 0 && $0.height > 0 }
        }
    }
}
