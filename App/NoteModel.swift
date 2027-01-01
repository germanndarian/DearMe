import AppKit
import DearMeCore
import Observation

/// One open note: what its window shows, and the saving of it.
@Observable
final class NoteModel {
    private(set) var note: Note
    /// The file's name without ".dearme": the note's title.
    private(set) var title: String
    private(set) var url: URL

    /// Called when the file is gone (deleted or thrown away while its window was open).
    @ObservationIgnored var onGone: (() -> Void)?
    /// Called when the user changes how the note looks.
    @ObservationIgnored var lookChanged: ((Note) -> Void)?
    /// The text view the note is typed in, for the List button.
    @ObservationIgnored weak var editor: ChecklistTextView?
    /// Dear Me's folder for notes that aren't placed yet.
    @ObservationIgnored private let looseFolder: URL

    /// Remembers the file itself, not its path, so the note is still found after a rename or a move in Finder.
    @ObservationIgnored private var bookmark: Data?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var unsaved = false

    init(url: URL, loose: URL) throws {
        looseFolder = loose
        note = try NoteFile.read(url)
        self.url = url
        title = NoteFile.title(of: url)
        bookmark = try? url.bookmarkData()
        // A note that lost its icon on the way here (a zip, a cloud drive) gets it back when it is opened.
        if !NoteFile.hasIcon(url) { NoteFile.drawIcon(of: note, onto: url) }
    }

    var text: String {
        get { note.text }
        set { change(savingAfter: .milliseconds(600)) { $0.text = newValue } }
    }

    /// True while the note is written but not stuck in any folder yet.
    var isLoose: Bool {
        url.deletingLastPathComponent().standardizedFileURL.path == looseFolder.standardizedFileURL.path
    }

    func setColour(_ colour: NoteColour) {
        changeLook { $0.colour = colour; $0.custom = nil }
    }

    /// A colour of the user's own, as 0xRRGGBB.
    func setCustom(_ colour: UInt32) { changeLook { $0.custom = colour } }
    func setPaper(_ paper: NotePaper) { changeLook { $0.paper = paper } }
    func setWriting(_ writing: NoteWriting) { changeLook { $0.writing = writing } }

    private func changeLook(_ edit: (inout Note) -> Void) {
        let before = note
        change(savingAfter: .zero, edit)
        if note != before { lookChanged?(note) }
    }

    func showInFinder() {
        save()
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Saves now if anything is waiting to be saved.
    func save() {
        pendingSave?.cancel()
        pendingSave = nil
        guard followFile() else { return }
        guard unsaved else { return }
        do {
            try NoteFile.write(note, to: url)
            unsaved = false
            NotificationCenter.default.post(name: .dearMeNoteSaved, object: nil)
        } catch {
            NSLog("Dear Me couldn't save %@: %@", url.path, error.localizedDescription)
        }
    }

    /// Finds the file again in case it was renamed or moved. False if it no longer exists.
    @discardableResult
    func followFile() -> Bool {
        var stale = false
        if let bookmark, let current = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale) {
            if current.standardizedFileURL != url.standardizedFileURL {
                url = current
                title = NoteFile.title(of: current)
            }
            if stale { self.bookmark = try? current.bookmarkData() }
        }
        let thrownAway = NoteFile.isInTrash(url)
        guard FileManager.default.fileExists(atPath: url.path), !thrownAway else {
            unsaved = false
            onGone?()
            return false
        }
        return true
    }

    private func change(savingAfter delay: Duration, _ edit: (inout Note) -> Void) {
        var next = note
        edit(&next)
        guard next != note else { return }
        next.touch()
        note = next
        unsaved = true
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }
}
