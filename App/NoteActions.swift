import AppKit
import DearMeCore

/// Everything Dear Me does with a note, in one place, so the panel, the menus, the shortcut and the note windows
/// all do it the same way.
final class NoteActions {
    let places: Places
    let settings: AppSettings
    let library: NoteLibrary
    let windows: NoteWindows

    init(places: Places, settings: AppSettings) {
        self.places = places
        self.settings = settings
        library = NoteLibrary(places: places)
        windows = NoteWindows(loose: places.loose)
        windows.lookChanged = { [settings] note in settings.used(note) }
        windows.actions = self
    }

    // MARK: Making and opening

    func open(_ url: URL) {
        library.remember(url)
        windows.show(url)
        library.refreshSoon()
    }

    /// A new loose note, open for typing.
    @discardableResult
    func newNote(colour: NoteColour? = nil) -> URL? {
        do {
            let url = try NoteFile.create(settings.newNote(colour: colour), in: places.loose)
            library.refresh()
            windows.show(url)
            return url
        } catch {
            complain("Dear Me couldn't make the note.", error)
            return nil
        }
    }

    /// A blank note dragged off the pad landed here: it becomes a file and opens for typing where it is.
    func padDropped(_ colour: NoteColour, at url: URL) throws {
        try NoteFile.write(settings.newNote(colour: colour), to: url)
        library.remember(url)
        library.refreshSoon()
        windows.show(url)
    }

    // MARK: Moving

    /// The name a note takes into a folder. One that is still called "Note" is named after what it says.
    func title(for found: FoundNote) -> String {
        let untitled = found.title.range(of: #"^Note( \d+)?$"#, options: .regularExpression) != nil
        return untitled ? NoteFile.suggestedTitle(for: current(found)) ?? found.title : found.title
    }

    /// A note dragged out of the panel landed here.
    func noteDropped(_ found: FoundNote, at url: URL) throws {
        // Dropped into the folder it is already in: nothing to do.
        guard url.deletingLastPathComponent().standardizedFileURL != found.folder.standardizedFileURL else { return }
        windows.save(found.url)
        try NoteFile.move(found.url, to: url)
        moved(to: url)
    }

    func put(_ found: FoundNote, into folder: URL) {
        guard folder.standardizedFileURL != found.folder.standardizedFileURL else { return }
        windows.save(found.url)
        do {
            moved(to: try NoteFile.move(found.url, into: folder, named: title(for: found)))
        } catch {
            complain("Dear Me couldn't move “\(found.title)”.", error)
        }
    }

    func putOnDesktop(_ found: FoundNote) { put(found, into: places.desktop) }

    /// Asks for a folder and moves the note there.
    func chooseFolder(for found: FoundNote) {
        let panel = NSOpenPanel()
        panel.title = "Move “\(found.title)”"
        panel.prompt = "Move Here"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        NSApp.activate()
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        put(found, into: folder)
    }

    private func moved(to url: URL) {
        library.remember(url)
        windows.followAll()
        library.refresh()
    }

    // MARK: The rest

    func trash(_ found: FoundNote) {
        do {
            try NoteFile.trash(found.url)
            windows.followAll()
            library.refresh()
        } catch {
            complain("Dear Me couldn't move “\(found.title)” to the Trash.", error)
        }
    }

    func setColour(_ colour: NoteColour, of found: FoundNote) {
        if let model = windows.model(for: found.url) {
            model.setColour(colour)
            model.save()
        } else if var note = try? NoteFile.read(found.url) {
            note.colour = colour
            note.custom = nil
            note.touch()
            _ = try? NoteFile.write(note, to: found.url)
            settings.used(note)
        }
        library.refresh()
    }

    func showInFinder(_ found: FoundNote) {
        NSWorkspace.shared.activateFileViewerSelecting([found.url])
    }

    func openFolder(_ group: NoteGroup) {
        NSWorkspace.shared.open(group.folder)
    }

    /// The note as it is right now, which for an open note can be ahead of its file.
    private func current(_ found: FoundNote) -> Note {
        windows.model(for: found.url)?.note ?? found.note
    }

    private func complain(_ message: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = error.localizedDescription
        NSApp.activate()
        alert.runModal()
    }
}
