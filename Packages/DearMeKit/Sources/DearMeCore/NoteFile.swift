import AppKit

/// Reading and writing a note's file, and keeping the file's icon a picture of the note.
public enum NoteFile {
    public nonisolated static let fileExtension = "dearme"
    /// The file type Dear Me declares in its Info.plist.
    public nonisolated static let typeIdentifier = "com.germanndarian.dearme.note"

    public nonisolated static func isNote(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == fileExtension
    }

    /// What Finder shows under the icon.
    public nonisolated static func title(of url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    /// A file name in `folder` that isn't taken yet: "Note", then "Note 2", "Note 3", …
    public nonisolated static func freeURL(named name: String = "Note", in folder: URL) -> URL {
        var url = folder.appendingPathComponent(name).appendingPathExtension(fileExtension)
        var count = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(name) \(count)").appendingPathExtension(fileExtension)
            count += 1
        }
        return url
    }

    public nonisolated static func isInTrash(_ url: URL) -> Bool {
        url.pathComponents.contains { $0 == ".Trash" || $0 == ".Trashes" }
    }

    /// A title for a note from what it says: its first line, cut at a word, without what a file name can't hold.
    /// Nil if the note says nothing yet.
    public nonisolated static func suggestedTitle(for note: Note) -> String? {
        var line = note.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        for box in [Checklist.open, Checklist.done] where line.hasPrefix(box) { line.removeFirst() }
        line = line.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
        guard !line.isEmpty else { return nil }
        guard line.count > 32 else { return line }
        let cut = line.prefix(32)
        let words = cut.split(separator: " ")
        return words.count > 1 ? words.dropLast().joined(separator: " ") : String(cut)
    }

    /// Makes a new note file in the folder, under a name that is still free. The folder is made if it is missing.
    @discardableResult
    public static func create(_ note: Note, named name: String = "Note", in folder: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = freeURL(named: name, in: folder)
        try write(note, to: url)
        return url
    }

    /// Moves a note into another folder and returns where it is now. The icon travels with it.
    @discardableResult
    public static func move(_ url: URL, into folder: URL, named name: String? = nil) throws -> URL {
        let destination = freeURL(named: name ?? title(of: url), in: folder)
        try move(url, to: destination)
        return destination
    }

    /// Moves a note to an exact place, which must be free.
    public static func move(_ url: URL, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: url, to: destination)
        // Across disks the move is a copy, and not every disk keeps the icon.
        if !hasIcon(destination), let note = try? read(destination) { drawIcon(of: note, onto: destination) }
        NSWorkspace.shared.noteFileSystemChanged(destination.deletingLastPathComponent().path)
    }

    /// Puts a note in the Trash, where it can be taken out again.
    public static func trash(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    public nonisolated static func read(_ url: URL) throws -> Note {
        try Note.decoded(from: Data(contentsOf: url))
    }

    /// Saves the note and draws it onto the file's icon. Returns false if macOS refused the icon;
    /// the note itself is saved either way.
    ///
    /// An existing file is overwritten in place, never replaced by a new one: replacing it (the usual
    /// "safe save") would drop the icon, and Finder tags and comments along with it.
    @discardableResult
    public static func write(_ note: Note, to url: URL) throws -> Bool {
        let data = try note.encoded()
        if FileManager.default.fileExists(atPath: url.path) {
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            // Written over the old text first and cut to length after, so the file is never empty on the way.
            try handle.seek(toOffset: 0)
            try handle.write(contentsOf: data)
            try handle.truncate(atOffset: UInt64(data.count))
        } else {
            try data.write(to: url, options: .withoutOverwriting)
        }

        return drawIcon(of: note, onto: url)
    }

    /// True if the file carries a custom icon. A note loses it when it travels through a plain zip,
    /// a non-Mac disk or some cloud drives; its text is still there.
    public nonisolated static func hasIcon(_ url: URL) -> Bool {
        getxattr(url.path, IconFork.forkName, nil, 0, 0, 0) > 0
    }

    /// Draws the note onto its file's icon and hides the ".dearme". Returns false if macOS refused the icon.
    @discardableResult
    public static func drawIcon(of note: Note, onto url: URL) -> Bool {
        // Two steps, and both are needed. macOS sets the icon first: that is the only way found so far that makes
        // an open Finder window redraw it. But macOS stores a full set of sizes, the large ones twice (about
        // 250 KB a note), so the same picture is then written again with only the sizes a note needs.
        let told = NSWorkspace.shared.setIcon(NoteRenderer.icon(for: note), forFile: url.path, options: [])
        let slimmed = IconFork.set(icns: NoteRenderer.icns(for: note), on: url)
        let iconSet = told || slimmed

        // Finder shows the title only, not "Title.dearme".
        var values = URLResourceValues()
        values.hasHiddenExtension = true
        var target = url
        try? target.setResourceValues(values)
        return iconSet
    }
}
