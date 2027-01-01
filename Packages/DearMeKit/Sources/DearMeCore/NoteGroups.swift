import Foundation

/// A note that was found on the Mac: where it is and what it says.
public nonisolated struct FoundNote: Identifiable, Equatable, Sendable {
    public let url: URL
    public let note: Note

    public init(url: URL, note: Note) {
        self.url = url
        self.note = note
    }

    public var id: String { url.path }
    public var title: String { NoteFile.title(of: url) }
    public var folder: URL { url.deletingLastPathComponent() }
}

/// The notes of one folder, as the panel shows them.
public nonisolated struct NoteGroup: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable { case loose, desktop, folder }

    public let kind: Kind
    public let folder: URL
    public let name: String
    /// Where the folder is, for telling two "Invoices" apart: "Documents › Work".
    public let hint: String
    public var notes: [FoundNote]

    public var id: String { folder.path }
}

public nonisolated enum NoteGroups {
    /// Sorts notes into their folders: loose ones first, then the Desktop, then the rest by name.
    public static func make(from notes: [FoundNote], places: Places) -> [NoteGroup] {
        let loose = places.loose.standardizedFileURL.path, desktop = places.desktop.standardizedFileURL.path
        var byFolder: [String: [FoundNote]] = [:]
        for note in notes { byFolder[note.folder.standardizedFileURL.path, default: []].append(note) }

        let groups = byFolder.map { path, notes -> NoteGroup in
            let folder = URL(fileURLWithPath: path, isDirectory: true)
            let sorted = notes.sorted { ($0.note.created, $0.url.path) < ($1.note.created, $1.url.path) }
            if path == loose {
                return NoteGroup(kind: .loose, folder: folder, name: "Loose", hint: "not placed yet", notes: sorted)
            }
            if path == desktop {
                return NoteGroup(kind: .desktop, folder: folder, name: "Desktop", hint: "", notes: sorted)
            }
            return NoteGroup(kind: .folder, folder: folder, name: FileManager.default.displayName(atPath: path),
                             hint: hint(for: folder, home: places.home), notes: sorted)
        }
        func rank(_ kind: NoteGroup.Kind) -> Int { kind == .loose ? 0 : kind == .desktop ? 1 : 2 }
        return groups.sorted { a, b in
            if rank(a.kind) != rank(b.kind) { return rank(a.kind) < rank(b.kind) }
            let byName = a.name.localizedStandardCompare(b.name)
            return byName == .orderedSame ? a.folder.path < b.folder.path : byName == .orderedAscending
        }
    }

    /// The folders above this one, from the home folder down: "Documents › Uni". A folder outside the home
    /// folder gets its whole path.
    public static func hint(for folder: URL, home: URL) -> String {
        let parent = folder.deletingLastPathComponent().standardizedFileURL.pathComponents
        let base = home.standardizedFileURL.pathComponents
        if parent.count >= base.count, Array(parent.prefix(base.count)) == base {
            return parent.dropFirst(base.count).joined(separator: " › ")
        }
        return parent.filter { $0 != "/" }.joined(separator: " › ")
    }

    /// True if every word of the search is in the note's title or text. Capitals and accents don't matter.
    public static func matches(_ note: FoundNote, query: String) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let haystack = note.title + "\n" + note.note.text
        return words.allSatisfy {
            haystack.range(of: String($0), options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    /// The groups with only the notes that match, and without the groups that are then empty.
    public static func filter(_ groups: [NoteGroup], query: String) -> [NoteGroup] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return groups }
        return groups.compactMap { group in
            var group = group
            group.notes = group.notes.filter { matches($0, query: query) }
            return group.notes.isEmpty ? nil : group
        }
    }

    /// "7 notes in 4 places"
    public static func summary(of groups: [NoteGroup]) -> String {
        let notes = groups.reduce(0) { $0 + $1.notes.count }
        if notes == 0 { return "No notes yet" }
        return "\(notes) \(notes == 1 ? "note" : "notes") in \(groups.count) \(groups.count == 1 ? "place" : "places")"
    }
}
