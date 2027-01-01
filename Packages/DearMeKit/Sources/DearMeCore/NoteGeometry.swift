import CoreGraphics

/// The shape of a note: a square of paper with a glue strip along the top and the bottom right corner folded up.
/// The icon and the note window both draw from this, so they always match.
public nonisolated enum NoteGeometry {
    /// How much of the paper's width the folded corner takes.
    public static let foldFraction: CGFloat = 0.22
    /// How much of the paper's height the glue strip takes.
    public static let stripFraction: CGFloat = 0.15

    /// The paper's outline. `yDown` is true where y grows downwards (SwiftUI) and false where it grows upwards (Core Graphics).
    public static func paper(in r: CGRect, yDown: Bool) -> CGPath {
        let f = r.width * foldFraction
        let (top, bottom, up) = edges(of: r, yDown: yDown)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: r.minX, y: top))
        path.addLine(to: CGPoint(x: r.maxX, y: top))
        path.addLine(to: CGPoint(x: r.maxX, y: bottom + up * f))
        path.addLine(to: CGPoint(x: r.maxX - f, y: bottom))
        path.addLine(to: CGPoint(x: r.minX, y: bottom))
        path.closeSubpath()
        return path
    }

    /// The folded corner, lying on the paper.
    public static func fold(in r: CGRect, yDown: Bool) -> CGPath {
        let f = r.width * foldFraction
        let (_, bottom, up) = edges(of: r, yDown: yDown)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: r.maxX - f, y: bottom + up * f))
        path.addLine(to: CGPoint(x: r.maxX, y: bottom + up * f))
        path.addLine(to: CGPoint(x: r.maxX - f, y: bottom))
        path.closeSubpath()
        return path
    }

    /// The glue strip along the top edge.
    public static func strip(in r: CGRect, yDown: Bool) -> CGRect {
        let height = r.height * stripFraction
        return CGRect(x: r.minX, y: yDown ? r.minY : r.maxY - height, width: r.width, height: height)
    }

    private static func edges(of r: CGRect, yDown: Bool) -> (top: CGFloat, bottom: CGFloat, up: CGFloat) {
        yDown ? (r.minY, r.maxY, -1) : (r.maxY, r.minY, 1)
    }
}
