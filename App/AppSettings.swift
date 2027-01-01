import AppKit
import DearMeCore
import Observation

/// What the user set in Settings. Kept in the app's preferences.
@Observable
final class AppSettings {
    @ObservationIgnored private let store: UserDefaults

    /// How a new note looks.
    var colour: NoteColour { didSet { store.set(colour.rawValue, forKey: "newNoteColour") } }
    var paper: NotePaper { didSet { store.set(paper.rawValue, forKey: "newNotePaper") } }
    var writing: NoteWriting { didSet { store.set(writing.rawValue, forKey: "newNoteWriting") } }
    /// New notes take the look of the note changed last, in place of a fixed one.
    var followsLastChoice: Bool { didSet { store.set(followsLastChoice, forKey: "followsLastChoice") } }

    /// The shortcut that makes a new note from any app.
    var shortcutIsOn: Bool { didSet { store.set(shortcutIsOn, forKey: "shortcutIsOn") } }
    var shortcut: Shortcut { didSet { store.set(try? JSONEncoder().encode(shortcut), forKey: "shortcut") } }

    /// ⌃⌥N
    static let standardShortcut = Shortcut.controlOption(45, "N")

    init(store: UserDefaults = .standard) {
        self.store = store
        colour = store.string(forKey: "newNoteColour").flatMap(NoteColour.init(rawValue:)) ?? .yellow
        paper = store.string(forKey: "newNotePaper").flatMap(NotePaper.init(rawValue:)) ?? .plain
        writing = store.string(forKey: "newNoteWriting").flatMap(NoteWriting.init(rawValue:)) ?? .marker
        followsLastChoice = store.object(forKey: "followsLastChoice") as? Bool ?? true
        shortcutIsOn = store.object(forKey: "shortcutIsOn") as? Bool ?? true
        shortcut = store.data(forKey: "shortcut").flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
            ?? Self.standardShortcut
    }

    /// A blank note with the look new notes have. A colour picked on the pad wins over the usual one.
    func newNote(colour picked: NoteColour? = nil) -> Note {
        Note(colour: picked ?? colour, paper: paper, writing: writing)
    }

    /// The user changed how a note looks. If new notes follow the last choice, they look like this from now on.
    func used(_ note: Note) {
        guard followsLastChoice else { return }
        if note.custom == nil, colour != note.colour { colour = note.colour }
        if paper != note.paper { paper = note.paper }
        if writing != note.writing { writing = note.writing }
    }
}
