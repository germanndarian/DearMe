#if DEBUG
import AppKit
import DearMeCore
import SwiftUI

/// `Dear Me --snapshots <folder>` writes pictures of the note icons and of the note window into a folder,
/// with made-up notes, and quits. For looking at a change without clicking through the app.
enum Snapshots {
    static func write(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = NSApplication.shared

        let samples: [(String, Note)] = [
            ("yellow-plain-marker", Note(text: "Final versions only. Drafts go in Old", colour: .yellow, tilt: -2)),
            ("pink-lined-hand", Note(text: "Hand in by Fri 15 Jan!", colour: .pink, paper: .lined, writing: .hand, tilt: 1.5)),
            ("blue-grid-clean", Note(text: "Ask Lena for the stats slides", colour: .blue, paper: .grid, writing: .clean, tilt: -1)),
            ("green-dots-typed", Note(text: "Sort these on Sunday", colour: .green, paper: .dots, writing: .typed, tilt: 2)),
            ("orange-empty", Note(colour: .orange, tilt: 0)),
        ]
        for (name, note) in samples {
            save(NoteRenderer.bitmap(of: note, pixels: 512), as: "icon-\(name).png", in: folder)
        }
        for pixels in [32, 64, 128] {
            save(NoteRenderer.bitmap(of: samples[0].1, pixels: pixels), as: "icon-size-\(pixels).png", in: folder)
        }

        let loose = folder.appendingPathComponent("home/Dear Me Support/Loose")
        let windows: [(String, Note)] = Array(samples.prefix(3)) + [
            ("teal-own-colour-checklist", Note(text: "Hand in by Fri 15 Jan!\n☑ Outline\n☑ First draft\n☐ References\n☐ Print 2 copies",
                                               colour: .blue, custom: 0x7fd6c8, tilt: 1)),
        ]
        // Each window shows its file's name as the title, so the files get names a real note would have.
        let titles = ["Read me first", "Deadline", "Ask Lena", "Deadline"]
        for (index, (name, note)) in windows.enumerated() {
            save(NoteRenderer.bitmap(of: note, pixels: 512), as: "icon-\(name).png", in: folder)
            let place = folder.appendingPathComponent("window-\(name)", isDirectory: true)
            try? FileManager.default.removeItem(at: place)
            guard let url = try? NoteFile.create(note, named: titles[index], in: place),
                  let model = try? NoteModel(url: url, loose: loose) else { continue }
            picture(of: NoteView(model: model, close: {}), size: NoteView.windowSize, as: "window-\(name).png", in: folder)
            try? FileManager.default.removeItem(at: place)
        }

        // The panel and Settings, over a made-up home folder inside the snapshot folder.
        let home = folder.appendingPathComponent("home", isDirectory: true)
        try? FileManager.default.removeItem(at: home)
        let places = Places.contained(in: home)
        let placed: [(String, String, Note)] = [
            ("Dear Me Support/Loose", "Note", Note(text: "Call the landlord back", colour: .orange, tilt: -1)),
            ("Documents/Uni/Semester 3", "Read me first", samples[0].1),
            ("Documents/Uni/Semester 3", "Deadline", windows[3].1),
            ("Documents/Uni/Semester 3", "Ask Lena", samples[2].1),
            ("Desktop", "Wi-Fi", Note(text: "Guest Wi-Fi is on the router", colour: .purple, tilt: 2)),
            ("Desktop", "Sort me", samples[3].1),
            ("Downloads", "Tax", Note(text: "Delete after the tax return", colour: .grey, paper: .lined, tilt: 1)),
        ]
        for (index, (place, name, note)) in placed.enumerated() {
            var note = note
            note.created = Date(timeIntervalSince1970: Double(index))
            _ = try? NoteFile.create(note, named: name, in: home.appendingPathComponent(place))
        }
        let settings = AppSettings(store: UserDefaults(suiteName: "com.germanndarian.dearme.snapshots") ?? .standard)
        let actions = NoteActions(places: places, settings: settings)
        for (name, query) in [("panel", ""), ("panel-search", "lena")] {
            let view = PanelView(actions: actions, listRoom: 700, onGlass: false, startingQuery: query)
            picture(of: view, size: nil, as: "\(name).png", in: folder)
        }
        picture(of: SettingsView(settings: settings, login: LoginItem()), size: nil, as: "settings.png", in: folder)
        let empty = NoteActions(places: Places.contained(in: folder.appendingPathComponent("empty-home")), settings: settings)
        picture(of: PanelView(actions: empty, onGlass: false), size: nil, as: "panel-empty.png", in: folder)
        try? FileManager.default.removeItem(at: home)
    }

    /// `Dear Me --samples <folder>` fills a folder with a few made-up folders and notes, icons drawn,
    /// for trying Dear Me and Finder on something that isn't real.
    static func writeSamples(to folder: URL) {
        _ = NSApplication.shared
        let semester = folder.appendingPathComponent("Semester 3", isDirectory: true)
        for name in ["Lectures", "Assignments", "Old"] {
            try? FileManager.default.createDirectory(at: semester.appendingPathComponent(name), withIntermediateDirectories: true)
        }
        let notes: [(URL, String, Note)] = [
            (semester, "Read me first", Note(text: "Final versions only. Drafts go in Old", colour: .yellow, tilt: -2)),
            (semester, "Deadline", Note(text: "Hand in by Fri 15 Jan!\n☑ Outline\n☐ References", colour: .pink, tilt: 1.5)),
            (semester, "Ask Lena", Note(text: "Ask Lena for the stats slides", colour: .blue, paper: .grid, writing: .clean, tilt: -1)),
            (folder.appendingPathComponent("Flat", isDirectory: true), "Landlord", Note(text: "Call the landlord back", colour: .orange, writing: .hand, tilt: 2)),
        ]
        for (place, name, note) in notes {
            let url = place.appendingPathComponent(name).appendingPathExtension(NoteFile.fileExtension)
            guard !FileManager.default.fileExists(atPath: url.path) else { continue }
            try? FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            _ = try? NoteFile.write(note, to: url)
        }
    }

    /// A picture of a view as it lays itself out, without putting a window on the screen.
    private static func picture(of view: some View, size: NSSize?, as name: String, in folder: URL) {
        let host = NSHostingView(rootView: view)
        let size = size ?? host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        // Views that size themselves after a first look (the panel's list) have their final size by now.
        let settled = host.fittingSize
        if settled != size {
            window.setContentSize(settled)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        }
        if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: rep)
            save(rep, as: name, in: folder)
        }
    }

    private static func save(_ rep: NSBitmapImageRep, as name: String, in folder: URL) {
        try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
    }
}
#endif
