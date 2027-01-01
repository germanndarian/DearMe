import AppKit
import DearMeCore
import SwiftUI

/// A picture of a note that can be clicked, right-clicked, and dragged out of the panel into a Finder window.
///
/// The drag is a file promise: Dear Me only says "a note file will come", Finder answers with the place it was
/// dropped at, and `onDrop` then puts the note exactly there.
struct DragTile: NSViewRepresentable {
    let image: NSImage
    /// What VoiceOver reads, and the tooltip.
    let label: String
    /// The name the file is promised under, without ".dearme".
    let title: () -> String
    let onClick: () -> Void
    let onDrop: (URL) throws -> Void
    var menu: (() -> NSMenu)?

    func makeNSView(context: Context) -> TileView { TileView() }

    func updateNSView(_ view: TileView, context: Context) {
        view.image = image
        view.title = title
        view.onClick = onClick
        view.onDrop = onDrop
        view.makeMenu = menu
        view.toolTip = label
        view.setAccessibilityLabel(label)
        view.needsDisplay = true
    }

    final class TileView: NSView, NSDraggingSource, NSFilePromiseProviderDelegate {
        var image = NSImage()
        var title: () -> String = { "Note" }
        var onClick: () -> Void = {}
        var onDrop: (URL) throws -> Void = { _ in }
        var makeMenu: (() -> NSMenu)?

        private var pressedAt: NSEvent?
        private var isDragging = false
        private var isPressed = false { didSet { needsDisplay = true } }

        override init(frame: NSRect) {
            super.init(frame: frame)
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }

        override func draw(_ dirtyRect: NSRect) {
            image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: isPressed ? 0.75 : 1)
        }

        /// The first click counts even while the panel isn't the key window.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            pressedAt = event
            isPressed = true
        }

        override func mouseDragged(with event: NSEvent) {
            guard let pressedAt, !isDragging else { return }
            let from = pressedAt.locationInWindow, to = event.locationInWindow
            // A few points of slack, so a shaky click is still a click.
            guard hypot(to.x - from.x, to.y - from.y) > 4 else { return }
            isDragging = true
            isPressed = false
            let promise = NSFilePromiseProvider(fileType: NoteFile.typeIdentifier, delegate: self)
            let item = NSDraggingItem(pasteboardWriter: promise)
            item.setDraggingFrame(bounds, contents: image)
            beginDraggingSession(with: [item], event: pressedAt, source: self)
        }

        override func mouseUp(with event: NSEvent) {
            let inside = bounds.contains(convert(event.locationInWindow, from: nil))
            let wasClick = pressedAt != nil && !isDragging && inside
            pressedAt = nil
            isPressed = false
            if wasClick { onClick() }
        }

        override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }

        override func accessibilityPerformPress() -> Bool {
            onClick()
            return true
        }

        // MARK: Dragging

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            // Notes go out to Finder. There is nowhere inside Dear Me to drop one.
            context == .outsideApplication ? .copy : []
        }

        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            isDragging = false
            pressedAt = nil
        }

        nonisolated func filePromiseProvider(_ provider: NSFilePromiseProvider, fileNameForType fileType: String) -> String {
            MainActor.assumeIsolated { title() } + "." + NoteFile.fileExtension
        }

        /// On the main queue, so the note can be written and its window opened right from here.
        nonisolated func operationQueue(for provider: NSFilePromiseProvider) -> OperationQueue { .main }

        nonisolated func filePromiseProvider(_ provider: NSFilePromiseProvider, writePromiseTo url: URL,
                                             completionHandler: @escaping (Error?) -> Void) {
            let failure: Error? = MainActor.assumeIsolated {
                do {
                    try onDrop(url)
                    return nil
                } catch {
                    return error
                }
            }
            completionHandler(failure)
        }
    }
}

/// Makes a menu item that runs a closure.
@MainActor
func ActionMenuItem(_ title: String, isOn: Bool = false, run: @escaping () -> Void) -> NSMenuItem {
    let action = MenuAction(run)
    let item = NSMenuItem(title: title, action: #selector(MenuAction.fire), keyEquivalent: "")
    item.target = action
    // The item doesn't hold on to its target, so it carries it along.
    item.representedObject = action
    item.state = isOn ? .on : .off
    return item
}

private final class MenuAction: NSObject {
    private let run: () -> Void
    init(_ run: @escaping () -> Void) { self.run = run }
    @objc func fire() { run() }
}
