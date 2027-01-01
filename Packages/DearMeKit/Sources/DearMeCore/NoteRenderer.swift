import AppKit

/// Draws a note as a picture: the icon Finder shows for its file.
public enum NoteRenderer {
    /// The sizes stored on a note's icon: the icns slot each goes into, and its width in pixels. Every size is in
    /// here once, and 512 pixels is the largest, enough for a sharp Quick Look. Finder shows the icon's weight as
    /// the file's size, so this list is what decides how heavy a note is.
    ///
    /// The slots are the Retina ones (16, 32, 128 and 256 points at 2x) plus 128 points at 1x. A Retina screen only
    /// looks in the 2x slots: with the same pictures in the 1x slots, Finder blew the 128 pixel one up and the
    /// writing went blurry. A screen that isn't Retina scales these down, which looks fine.
    static let iconSizes: [(slot: String, pixels: Int)] = [
        ("ic11", 32), ("ic12", 64), ("ic07", 128), ("ic13", 256), ("ic14", 512),
    ]

    /// Below this many pixels the text and the paper's pattern are left out: they would only be noise.
    static let smallestSizeWithText = 64

    /// The note as an icns file, with exactly the sizes in `iconSizes`.
    static func icns(for note: Note) -> Data {
        IconFork.icns(iconSizes.compactMap { size in
            bitmap(of: note, pixels: size.pixels).representation(using: .png, properties: [:])
                .map { IconFork.Picture(slot: size.slot, png: $0) }
        })
    }

    /// The note as an image with every size in it, for `NSWorkspace.setIcon`.
    public static func icon(for note: Note) -> NSImage {
        let image = NSImage(size: NSSize(width: 512, height: 512))
        for size in iconSizes {
            let rep = bitmap(of: note, pixels: size.pixels)
            rep.size = NSSize(width: size.pixels, height: size.pixels)
            image.addRepresentation(rep)
        }
        return image
    }

    /// One square picture of the note, `pixels` wide.
    public static func bitmap(of note: Note, pixels: Int) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        guard let graphics = NSGraphicsContext(bitmapImageRep: rep) else { return rep }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        draw(note, in: graphics.cgContext, side: CGFloat(pixels), detailed: pixels >= smallestSizeWithText)
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    public static func font(for writing: NoteWriting, size: CGFloat) -> NSFont {
        switch writing {
        case .marker:
            return NSFont(name: "MarkerFelt-Wide", size: size) ?? .boldSystemFont(ofSize: size)
        case .hand:
            return NSFont(name: "BradleyHandITCTT-Bold", size: size * 1.05) ?? .boldSystemFont(ofSize: size)
        case .clean:
            let base = NSFont.systemFont(ofSize: size * 0.92, weight: .semibold)
            guard let rounded = base.fontDescriptor.withDesign(.rounded) else { return base }
            return NSFont(descriptor: rounded, size: size * 0.92) ?? base
        case .typed:
            return .monospacedSystemFont(ofSize: size * 0.82, weight: .medium)
        }
    }

    /// The size the text is drawn at so that all of it fits in `box`, between `largest` and `smallest`.
    static func fittingFontSize(for text: String, writing: NoteWriting, in box: CGSize,
                                largest: CGFloat, smallest: CGFloat) -> CGFloat {
        var size = largest
        while size > smallest {
            let bounds = NoteText.attributed(text, writing: writing, size: size, ink: .black).boundingRect(
                with: CGSize(width: box.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin])
            if bounds.height <= box.height && bounds.width <= box.width { break }
            size *= 0.94
        }
        return max(size, smallest)
    }

    private static func draw(_ note: Note, in ctx: CGContext, side: CGFloat, detailed: Bool) {
        let tint = note.tint
        ctx.translateBy(x: side / 2, y: side / 2)
        ctx.rotate(by: note.tilt * .pi / 180)
        ctx.translateBy(x: -side / 2, y: -side / 2)

        // The paper sits a little above the middle, so its shadow has room below.
        let margin = side * 0.08
        let rect = CGRect(x: margin, y: margin + side * 0.02, width: side - 2 * margin, height: side - 2 * margin)
        let paper = NoteGeometry.paper(in: rect, yDown: false)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -side * 0.022), blur: side * 0.045,
                      color: CGColor(gray: 0, alpha: 0.38))
        ctx.addPath(paper)
        ctx.setFillColor(color(tint.paper))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(paper)
        ctx.clip()
        if detailed { drawPattern(note.paper, in: ctx, rect: rect, ink: tint.ink, side: side) }
        ctx.setFillColor(color(tint.strip))
        ctx.fill(NoteGeometry.strip(in: rect, yDown: false))
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: -side * 0.006, height: side * 0.006), blur: side * 0.016,
                      color: CGColor(gray: 0, alpha: 0.28))
        ctx.addPath(NoteGeometry.fold(in: rect, yDown: false))
        ctx.setFillColor(color(tint.fold))
        ctx.fillPath()
        ctx.restoreGState()

        guard detailed, !note.text.isEmpty else { return }
        let box = CGRect(x: rect.minX + rect.width * 0.09, y: rect.minY + rect.height * 0.12,
                         width: rect.width * 0.82, height: rect.height * 0.68)
        let size = fittingFontSize(for: note.text, writing: note.writing, in: box.size,
                                   largest: rect.width * 0.24, smallest: rect.width * 0.08)
        let ink = NSColor(cgColor: color(tint.ink)) ?? .black
        ctx.saveGState()
        ctx.addPath(paper)
        ctx.clip()
        NoteText.attributed(note.text, writing: note.writing, size: size, ink: ink).draw(in: box)
        ctx.restoreGState()
    }

    private static func drawPattern(_ pattern: NotePaper, in ctx: CGContext, rect: CGRect, ink: UInt32, side: CGFloat) {
        let line = max(1, side * 0.005)
        let below = rect.maxY - rect.height * NoteGeometry.stripFraction
        ctx.setFillColor(color(ink, alpha: pattern == .dots ? 0.32 : 0.16))
        switch pattern {
        case .plain:
            break
        case .lined:
            let gap = rect.height * 0.14
            var y = below - gap
            while y > rect.minY {
                ctx.fill(CGRect(x: rect.minX, y: y, width: rect.width, height: line))
                y -= gap
            }
        case .grid:
            let gap = rect.width * 0.1
            var y = below - gap
            while y > rect.minY {
                ctx.fill(CGRect(x: rect.minX, y: y, width: rect.width, height: line))
                y -= gap
            }
            var x = rect.minX + gap
            while x < rect.maxX {
                ctx.fill(CGRect(x: x, y: rect.minY, width: line, height: below - rect.minY))
                x += gap
            }
        case .dots:
            let gap = rect.width * 0.1
            let dot = max(1.5, side * 0.012)
            var y = below - gap
            while y > rect.minY {
                var x = rect.minX + gap
                while x < rect.maxX {
                    ctx.fillEllipse(in: CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot))
                    x += gap
                }
                y -= gap
            }
        }
    }

    private static func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
    }
}
