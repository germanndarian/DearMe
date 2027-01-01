import Foundation

/// Checklists inside a note's text. An item is a line that starts with ☐ or ☑, so a note stays plain text
/// that reads fine anywhere. Positions are counted the way a text view counts them (UTF-16).
public nonisolated enum Checklist {
    public static let open = "☐"
    public static let done = "☑"

    public struct Line: Equatable, Sendable {
        /// The line without its line break.
        public let range: NSRange
        /// True for a ticked item, false for an open one, nil for a line that is no item.
        public let done: Bool?
    }

    public static func lines(of text: String) -> [Line] {
        let ns = text as NSString
        var lines: [Line] = []
        var location = 0
        while location < ns.length {
            var start = 0, end = 0, contentsEnd = 0
            ns.getLineStart(&start, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: location, length: 0))
            let range = NSRange(location: start, length: contentsEnd - start)
            lines.append(Line(range: range, done: state(of: ns.substring(with: range))))
            // A line break at the very end means one more, empty line after it.
            if end == ns.length, end > contentsEnd { lines.append(Line(range: NSRange(location: end, length: 0), done: nil)) }
            location = end
        }
        if lines.isEmpty { lines.append(Line(range: NSRange(location: 0, length: 0), done: nil)) }
        return lines
    }

    static func state(of line: String) -> Bool? {
        line.hasPrefix(open) ? false : line.hasPrefix(done) ? true : nil
    }

    /// The line the position is on.
    static func line(at location: Int, in text: String) -> Line? {
        lines(of: text).last { $0.range.location <= location }
    }

    /// True if the position is on an item's box, where a click ticks it.
    public static func isBox(at location: Int, in text: String) -> Bool {
        guard let line = line(at: location, in: text), line.done != nil else { return false }
        return location == line.range.location
    }

    /// The text with the item on that line ticked or unticked. Nil if the line is no item.
    public static func toggled(_ text: String, lineAt location: Int) -> String? {
        guard let line = line(at: location, in: text), let done = line.done else { return nil }
        return (text as NSString).replacingCharacters(in: NSRange(location: line.range.location, length: 1),
                                                      with: done ? open : self.done)
    }

    /// The List button: turns the selected lines into items, or back into plain lines if all of them are items.
    /// Returns the new text and where the cursor goes.
    public static func listToggled(_ text: String, selection: NSRange) -> (text: String, cursor: Int) {
        let all = lines(of: text)
        let end = selection.location + selection.length
        let touched = all.filter { $0.range.location <= end && $0.range.location + $0.range.length >= selection.location }
        let written = touched.filter { $0.range.length > 0 || touched.count == 1 }
        let removing = !written.isEmpty && written.allSatisfy { $0.done != nil }

        let result = NSMutableString(string: text)
        var cursor = end
        // From the back, so the positions of the lines before stay right.
        for line in written.reversed() {
            if removing {
                let rest = (text as NSString).substring(with: line.range).dropFirst()
                let prefix = 1 + (rest.hasPrefix(" ") ? 1 : 0)
                result.deleteCharacters(in: NSRange(location: line.range.location, length: prefix))
                if line.range.location < end { cursor -= min(prefix, end - line.range.location) }
            } else if line.done == nil {
                result.insert(open + " ", at: line.range.location)
                if line.range.location <= end { cursor += 2 }
            }
        }
        return (result as String, max(0, min(cursor, result.length)))
    }

    /// What Return does on an item: the next line starts with an open box, and Return on an item with nothing
    /// written ends the list. Nil if the cursor is not on an item, so Return does what it always does.
    public static func afterReturn(_ text: String, at location: Int) -> (text: String, cursor: Int)? {
        guard let line = line(at: location, in: text), line.done != nil else { return nil }
        let ns = text as NSString
        let written = ns.substring(with: line.range).dropFirst().trimmingCharacters(in: .whitespaces)
        if written.isEmpty {
            return (ns.replacingCharacters(in: line.range, with: ""), line.range.location)
        }
        // Return in front of the box pushes the item down instead of splitting its box off.
        guard location > line.range.location else { return nil }
        return (ns.replacingCharacters(in: NSRange(location: location, length: 0), with: "\n" + open + " "), location + 3)
    }
}
