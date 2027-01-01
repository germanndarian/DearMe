#if DEBUG
import AppKit
import DearMeCore

/// Switches for trying the real app without a hand on the mouse, and without touching real folders.
/// Debug builds only. All of them are environment variables.
///
/// (`DEARME_HOME` and `DEARME_SPOTLIGHT` work in every build: see `TryOut`.)
/// - `DEARME_TYPE=<text>`: half a second after a note opens, types the text at the end of it, through the
///   window's own text view, so it takes the same road as the keyboard.
/// - `DEARME_SNAPSHOT=<folder>`: two seconds after a note opens, saves a picture of its window there. With
///   `DEARME_PANEL`, a picture of the panel too.
/// - `DEARME_TICK=<n>`: a good second after a note opens, presses the mouse on its nth checklist box.
/// - `DEARME_PANEL=1`: opens the panel at the start and keeps it open.
/// - `DEARME_DO=<steps>`: runs steps one second apart, separated by ";":
///   `new:<colour>` (what a click on the pad does), `drop:<colour>:<folder>` (what dropping a pad note into that
///   folder does), `move:<title>:<folder>`, `desktop:<title>`, `colour:<title>:<colour>`, `trash:<title>`,
///   `settings`, `quit`.
enum DebugHooks {
    private static let environment = ProcessInfo.processInfo.environment

    static func started(_ app: AppDelegate) {
        if environment["DEARME_PANEL"] != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                app.status.panel.pin()
                app.status.showPanel()
            }
        }
        let steps = (environment["DEARME_DO"] ?? "").split(separator: ";").map(String.init)
        for (index, step) in steps.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1 + Double(index)) { run(step, app) }
        }
        if let folder = environment["DEARME_SNAPSHOT"], environment["DEARME_PANEL"] != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2 + Double(steps.count)) {
                WindowPictures.save(app.status.panel.picture, frame: app.status.panel.frame,
                                    to: URL(fileURLWithPath: folder, isDirectory: true).appendingPathComponent("Panel.png"))
            }
        }
    }

    private static func run(_ step: String, _ app: AppDelegate) {
        let parts = step.split(separator: ":", maxSplits: 2).map(String.init)
        let actions: NoteActions = app.actions
        func note(_ title: String) -> FoundNote? {
            actions.library.refresh()
            return actions.library.notes.first { $0.title == title }
        }
        func folder(_ path: String) -> URL { URL(fileURLWithPath: path, isDirectory: true) }
        do {
            switch (parts.first ?? "", parts.count) {
            case ("new", _):
                actions.newNote(colour: parts.count > 1 ? NoteColour(rawValue: parts[1]) : nil)
            case ("drop", 3):
                try FileManager.default.createDirectory(at: folder(parts[2]), withIntermediateDirectories: true)
                try actions.padDropped(NoteColour(rawValue: parts[1]) ?? .yellow, at: NoteFile.freeURL(in: folder(parts[2])))
            case ("move", 3):
                guard let found = note(parts[1]) else { return NSLog("Dear Me: no note called %@", parts[1]) }
                // The same road a drag from the panel takes: Finder names the place, the note goes exactly there.
                try actions.noteDropped(found, at: NoteFile.freeURL(named: actions.title(for: found), in: folder(parts[2])))
            case ("desktop", 2):
                note(parts[1]).map(actions.putOnDesktop)
            case ("colour", 3):
                if let found = note(parts[1]), let colour = NoteColour(rawValue: parts[2]) { actions.setColour(colour, of: found) }
            case ("trash", 2):
                note(parts[1]).map(actions.trash)
            case ("settings", _):
                app.showSettings()
            case ("quit", _):
                NSApp.terminate(nil)
            default:
                NSLog("Dear Me: unknown step %@", step)
            }
        } catch {
            NSLog("Dear Me: step %@ failed: %@", step, error.localizedDescription)
        }
    }

    static func noteShown(_ window: NSWindow, title: String) {
        if let text = environment["DEARME_TYPE"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard let editor = textView(in: window.contentView) else { return NSLog("Dear Me: no text view found") }
                editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
                for (index, line) in text.components(separatedBy: "\\n").enumerated() {
                    // Return goes the way the Return key goes, so lists continue as they do when typed.
                    if index > 0 { editor.insertNewline(nil) }
                    editor.insertText(line, replacementRange: NSRange(location: NSNotFound, length: 0))
                }
            }
        }
        if let number = environment["DEARME_TICK"].flatMap(Int.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                guard let editor = textView(in: window.contentView) as? ChecklistTextView else { return }
                click(box: number, in: editor)
            }
        }
        if let folder = environment["DEARME_SNAPSHOT"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                guard let view = window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
                view.cacheDisplay(in: view.bounds, to: rep)
                let url = URL(fileURLWithPath: folder, isDirectory: true).appendingPathComponent("\(title).png")
                try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
                try? rep.representation(using: .png, properties: [:])?.write(to: url)
            }
        }
    }

    /// Presses the mouse on the nth checklist box (from 1), at the spot where the box is drawn, by handing the
    /// text view a mouse-down of its own. Nothing is sent to the system, and the real pointer stays put.
    private static func click(box number: Int, in editor: ChecklistTextView) {
        let items = Checklist.lines(of: editor.string).filter { $0.done != nil }
        guard items.indices.contains(number - 1), let layout = editor.layoutManager, let container = editor.textContainer,
              let window = editor.window else { return NSLog("Dear Me: no box number %d", number) }
        let glyph = layout.glyphIndexForCharacter(at: items[number - 1].range.location)
        let line = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        _ = container
        // A few points into the box, in the middle of its line.
        let inView = NSPoint(x: line.minX + layout.location(forGlyphAt: glyph).x + 6 + editor.textContainerOrigin.x,
                             y: line.midY + editor.textContainerOrigin.y)
        guard let press = NSEvent.mouseEvent(with: .leftMouseDown, location: editor.convert(inView, to: nil), modifierFlags: [],
                                             timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                             context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return }
        editor.mouseDown(with: press)
    }

    private static func textView(in view: NSView?) -> NSTextView? {
        guard let view else { return nil }
        if let found = view as? NSTextView { return found }
        for child in view.subviews {
            if let found = textView(in: child) { return found }
        }
        return nil
    }
}

/// A real picture of one of Dear Me's own windows, glass and shadow included. It is taken by the window server
/// from this app's windows only, over a plain backdrop, so nothing else on the screen is ever in it.
enum WindowPictures {
    private typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?

    /// May sit under the menu bar too, where macOS would otherwise push a window down.
    private final class Ground: NSWindow {
        override func constrainFrameRect(_ frame: NSRect, to screen: NSScreen?) -> NSRect { frame }
    }

    static func save(_ window: NSWindow, frame: NSRect, to file: URL) {
        // Looked up at runtime and checked, so a macOS without it only means no picture.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray") else {
            return NSLog("Dear Me: no window pictures on this macOS")
        }
        let capture = unsafeBitCast(symbol, to: Capture.self)
        let ground = frame.insetBy(dx: -36, dy: -36)
        let backdrop = Ground(contentRect: ground, styleMask: [.borderless], backing: .buffered, defer: false)
        backdrop.isReleasedWhenClosed = false
        backdrop.level = .modalPanel
        backdrop.ignoresMouseEvents = true
        backdrop.backgroundColor = NSColor(white: 0.8, alpha: 1)
        backdrop.setFrame(ground, display: true)
        backdrop.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            defer { backdrop.orderOut(nil) }
            // The window server counts from the top left.
            let area = CGRect(x: ground.minX, y: NSScreen.screens[0].frame.maxY - ground.maxY, width: ground.width, height: ground.height)
            var ids = [window, backdrop].map { UnsafeRawPointer(bitPattern: UInt($0.windowNumber)) }
            guard let list = CFArrayCreate(nil, &ids, ids.count, nil), let picture = capture(area, list, 0)?.takeRetainedValue() else {
                return NSLog("Dear Me: no picture")
            }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])?.write(to: file)
        }
    }
}
#endif
