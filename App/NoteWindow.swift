import AppKit
import DearMeCore
import SwiftUI

/// Every note window that is open, so a note opens once and not twice.
final class NoteWindows {
    private var open: [NoteWindowController] = []
    private let loose: URL
    /// Called when the user changes how a note looks.
    var lookChanged: ((Note) -> Void)?
    weak var actions: NoteActions?

    init(loose: URL) {
        self.loose = loose
    }

    /// Opens the note's window, or brings it forward if it is open already.
    func show(_ url: URL) {
        followAll()
        if let existing = controller(for: url) {
            existing.show()
            return
        }
        do {
            let model = try NoteModel(url: url, loose: loose)
            model.lookChanged = { [weak self] note in self?.lookChanged?(note) }
            let controller = NoteWindowController(model: model, actions: actions, near: NSEvent.mouseLocation)
            controller.onClose = { [weak self, weak controller] in
                self?.open.removeAll { $0 === controller }
            }
            open.append(controller)
            controller.show()
        } catch {
            let alert = NSAlert()
            alert.messageText = "Dear Me can't open “\(NoteFile.title(of: url))”."
            alert.informativeText = "The file doesn't look like a note: \(error.localizedDescription)"
            NSApp.activate()
            alert.runModal()
        }
    }

    /// The open note at this place, if it is open.
    func model(for url: URL) -> NoteModel? { controller(for: url)?.model }

    /// Writes an open note's unsaved changes to its file right now.
    func save(_ url: URL) { model(for: url)?.save() }

    /// Lets every open note find its file again, after notes were moved or thrown away.
    func followAll() {
        for controller in open {
            controller.model.followFile()
        }
    }

    func saveAll() {
        for controller in open {
            controller.model.save()
        }
    }

    private func controller(for url: URL) -> NoteWindowController? {
        let wanted = url.resolvingSymlinksInPath().standardizedFileURL
        return open.first { $0.model.url.resolvingSymlinksInPath().standardizedFileURL == wanted }
    }
}

/// The small window a note opens in. It has no title bar: the note draws its own.
final class NotePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Esc closes the note.
    override func cancelOperation(_ sender: Any?) { close() }

    /// ⌘W, from the File menu.
    @objc func closeNote(_ sender: Any?) { close() }
}

final class NoteWindowController: NSObject, NSWindowDelegate {
    let model: NoteModel
    var onClose: (() -> Void)?
    private let panel: NotePanel

    init(model: NoteModel, actions: NoteActions?, near point: NSPoint) {
        self.model = model
        let size = NoteView.windowSize
        panel = NotePanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                          backing: .buffered, defer: false)
        super.init()

        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false                 // the note draws its own, in its own shape
        // Dear Me has no Dock icon, so a note that slipped behind another window would be hard to find again.
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.moveToActiveSpace]
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: NoteView(model: model, actions: actions, close: { [weak self] in self?.close() }))
        panel.setFrame(Self.frame(of: size, near: point), display: false)

        model.onGone = { [weak self] in self?.close() }
    }

    func show() {
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        #if DEBUG
        DebugHooks.noteShown(panel, title: model.title)
        #endif
    }

    func close() {
        panel.close()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        model.followFile()
    }

    func windowWillClose(_ notification: Notification) {
        model.onGone = nil
        model.save()
        onClose?()
    }

    /// The window goes where the pointer is (that is where the note was double-clicked), kept on its screen.
    private static func frame(of size: NSSize, near point: NSPoint) -> NSRect {
        var frame = NSRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            frame.origin.x = min(max(frame.minX, visible.minX), visible.maxX - size.width)
            frame.origin.y = min(max(frame.minY, visible.minY), visible.maxY - size.height)
        }
        return frame
    }
}
