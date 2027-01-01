import AppKit
import DearMeCore
import SwiftUI

/// Where a note is typed. A real text view, so a click on a checklist box can tick it and Return can go on
/// with the list.
struct NoteEditor: NSViewRepresentable {
    let model: NoteModel
    static let fontSize: CGFloat = 22

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeNSView(context: Context) -> NSScrollView {
        let text = ChecklistTextView(usingTextLayoutManager: false)
        text.delegate = context.coordinator
        text.drawsBackground = false
        text.isRichText = false
        text.allowsUndo = true
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.textContainerInset = NSSize(width: 0, height: 0)
        text.textContainer?.lineFragmentPadding = 4
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        text.setAccessibilityLabel("Note")
        text.string = model.note.text
        model.editor = text

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.documentView = text
        context.coordinator.restyle(text)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let text = scroll.documentView as? ChecklistTextView else { return }
        // Reading these here is what makes SwiftUI call again when they change.
        let note = model.note
        if text.string != note.text {
            let selection = text.selectedRange()
            text.string = note.text
            text.setSelectedRange(NSRange(location: min(selection.location, (note.text as NSString).length), length: 0))
        }
        context.coordinator.restyle(text)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let model: NoteModel
        private var styledFor: (text: String, writing: NoteWriting, ink: UInt32)?

        init(model: NoteModel) { self.model = model }

        func textDidChange(_ notification: Notification) {
            guard let text = notification.object as? ChecklistTextView else { return }
            model.text = text.string
            restyle(text)
        }

        /// Gives the text its writing and ink, and strikes through what is ticked.
        func restyle(_ text: ChecklistTextView) {
            let note = model.note, ink = note.tint.ink
            if let styledFor, styledFor.text == text.string, styledFor.writing == note.writing, styledFor.ink == ink { return }
            styledFor = (text.string, note.writing, ink)
            let colour = NSColor(Color(hex: ink))
            if let storage = text.textStorage {
                storage.beginEditing()
                NoteText.style(storage, writing: note.writing, size: NoteEditor.fontSize, ink: colour)
                storage.endEditing()
            }
            text.typingAttributes = NoteText.attributes(writing: note.writing, size: NoteEditor.fontSize, ink: colour)
            text.insertionPointColor = colour
        }
    }
}

/// A text view that knows about checklist items.
final class ChecklistTextView: NSTextView {
    /// A click on an item's box ticks it. Anywhere else it is an ordinary click.
    override func mouseDown(with event: NSEvent) {
        if let location = boxLocation(at: convert(event.locationInWindow, from: nil)),
           let ticked = Checklist.toggled(string, lineAt: location) {
            replaceAll(with: ticked, cursor: selectedRange().location)
            return
        }
        super.mouseDown(with: event)
    }

    override func insertNewline(_ sender: Any?) {
        let selection = selectedRange()
        if selection.length == 0, let next = Checklist.afterReturn(string, at: selection.location) {
            replaceAll(with: next.text, cursor: next.cursor)
        } else {
            super.insertNewline(sender)
        }
    }

    /// The List button: the selected lines become checklist items, or plain lines again.
    func toggleList() {
        let next = Checklist.listToggled(string, selection: selectedRange())
        replaceAll(with: next.text, cursor: next.cursor)
        window?.makeFirstResponder(self)
    }

    /// The position of the box under this point, if there is one.
    private func boxLocation(at point: NSPoint) -> Int? {
        guard let layoutManager, let textContainer, !string.isEmpty else { return nil }
        let inContainer = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
        let glyph = layoutManager.glyphIndex(for: inContainer, in: textContainer)
        let location = layoutManager.characterIndexForGlyph(at: glyph)
        guard Checklist.isBox(at: location, in: string) else { return nil }
        // The nearest glyph is also "hit" by a click far off to the side, so check the click is on the box itself,
        // with a little room around it because it is small.
        let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        let left = line.minX + layoutManager.location(forGlyphAt: glyph).x
        let right = glyph + 1 < layoutManager.numberOfGlyphs && layoutManager.lineFragmentRect(forGlyphAt: glyph + 1, effectiveRange: nil) == line
            ? line.minX + layoutManager.location(forGlyphAt: glyph + 1).x : left + 18
        let onBox = (left - 4...right + 2).contains(inContainer.x) && (line.minY...line.maxY).contains(inContainer.y)
        return onBox ? location : nil
    }

    /// Swaps the whole text in one step that Undo takes back in one step.
    private func replaceAll(with text: String, cursor: Int) {
        let whole = NSRange(location: 0, length: (string as NSString).length)
        guard shouldChangeText(in: whole, replacementString: text) else { return }
        textStorage?.replaceCharacters(in: whole, with: text)
        didChangeText()
        setSelectedRange(NSRange(location: min(cursor, (text as NSString).length), length: 0))
    }
}
