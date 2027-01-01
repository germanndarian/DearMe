import AppKit

/// How a note's text looks: its writing and ink, and ticked checklist items struck through.
/// The icon and the note window both use this, so they match.
public enum NoteText {
    public static func attributes(writing: NoteWriting, size: CGFloat, ink: NSColor) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineHeightMultiple = 0.92
        return [.font: NoteRenderer.font(for: writing, size: size), .foregroundColor: ink, .paragraphStyle: paragraph]
    }

    public static func attributed(_ text: String, writing: NoteWriting, size: CGFloat, ink: NSColor) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text)
        style(result, writing: writing, size: size, ink: ink)
        return result
    }

    /// Styles the whole text in place.
    public static func style(_ text: NSMutableAttributedString, writing: NoteWriting, size: CGFloat, ink: NSColor) {
        let whole = NSRange(location: 0, length: text.length)
        text.setAttributes(attributes(writing: writing, size: size, ink: ink), range: whole)
        for line in Checklist.lines(of: text.string) where line.done == true && line.range.length > 1 {
            // The box stays clear; what is written after it fades and is struck through.
            let written = NSRange(location: line.range.location + 1, length: line.range.length - 1)
            text.addAttributes([.foregroundColor: ink.withAlphaComponent(0.5),
                                .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                                .strikethroughColor: ink.withAlphaComponent(0.6)], range: written)
        }
    }
}
