import Foundation
import Testing
@testable import DearMeCore

struct NoteFinderTests {
    private func inTemporaryFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("DearMeTests-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    @Test func findsNotesBelowAFolder() throws {
        try inTemporaryFolder { root in
            let places = Places.contained(in: root)
            try NoteFile.create(Note(text: "loose"), in: places.loose)
            try NoteFile.create(Note(text: "deep"), named: "Deep", in: root.appendingPathComponent("A/B"))
            try Data("not a note".utf8).write(to: root.appendingPathComponent("A/readme.txt"))
            try Data("broken".utf8).write(to: root.appendingPathComponent("A/Broken.dearme"))

            let urls = NoteFinder.notes(below: root)
            #expect(urls.count == 3)
            // Read twice over, the broken one left out.
            let notes = NoteFinder.read(urls + urls)
            #expect(Set(notes.map(\.note.text)) == ["loose", "deep"])
            #expect(NoteFinder.notes(in: places.loose).count == 1)
            let groups = NoteGroups.make(from: notes, places: places)
            #expect(groups.map(\.name) == ["Loose", "B"])
            #expect(groups[1].hint == "A")
        }
    }

    @Test func movingKeepsTheIconAndFindsAFreeName() throws {
        try inTemporaryFolder { root in
            let from = try NoteFile.create(Note(text: "Call the landlord back"), in: root.appendingPathComponent("Loose"))
            let target = root.appendingPathComponent("Flat")
            try NoteFile.create(Note(), named: "Call the landlord back", in: target)

            let moved = try NoteFile.move(from, into: target, named: "Call the landlord back")
            #expect(moved.lastPathComponent == "Call the landlord back 2.dearme")
            #expect(!FileManager.default.fileExists(atPath: from.path))
            #expect(NoteFile.hasIcon(moved))
            let back = try NoteFile.read(moved)
            #expect(back.text == "Call the landlord back")
        }
    }

    @Test func suggestsATitleFromTheText() {
        #expect(NoteFile.suggestedTitle(for: Note(text: "Call the landlord back\nMon to Fri")) == "Call the landlord back")
        #expect(NoteFile.suggestedTitle(for: Note(text: "☐ Scan: page 1/2")) == "Scan- page 1-2")
        #expect(NoteFile.suggestedTitle(for: Note(text: "Final versions only. Drafts go in the folder called Old")) == "Final versions only. Drafts go")
        #expect(NoteFile.suggestedTitle(for: Note(text: "  \n")) == nil)
        #expect(NoteFile.suggestedTitle(for: Note()) == nil)
    }

    @Test func theRegistryRemembersAndForgets() throws {
        try inTemporaryFolder { root in
            let file = root.appendingPathComponent("Support/notes.json")
            let here = try NoteFile.create(Note(), in: root)
            var registry = NoteRegistry.load(from: file)
            #expect(registry.paths.isEmpty)
            registry.add(here)
            registry.add(root.appendingPathComponent("Gone.dearme"))
            registry.save(to: file)

            var again = NoteRegistry.load(from: file)
            #expect(again.paths.count == 2)
            let forgot = again.prune()
            #expect(forgot)
            #expect(again.urls == [here.standardizedFileURL])
            let forgotMore = again.prune()
            #expect(!forgotMore)
        }
    }

    @Test func notesInTheTrashDontCount() {
        #expect(NoteFile.isInTrash(URL(fileURLWithPath: "/Users/you/.Trash/Old.dearme")))
        #expect(NoteFile.isInTrash(URL(fileURLWithPath: "/Volumes/Stick/.Trashes/501/Old.dearme")))
        #expect(!NoteFile.isInTrash(URL(fileURLWithPath: "/Users/you/Trash talk/Old.dearme")))
    }
}
