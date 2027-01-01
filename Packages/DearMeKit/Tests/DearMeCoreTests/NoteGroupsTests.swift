import Foundation
import Testing
@testable import DearMeCore

struct NoteGroupsTests {
    private let places = Places.contained(in: URL(fileURLWithPath: "/Users/you"))

    private func found(_ path: String, _ text: String = "", created: TimeInterval = 0) -> FoundNote {
        FoundNote(url: URL(fileURLWithPath: path), note: Note(text: text, now: Date(timeIntervalSince1970: created)))
    }

    @Test func sortsNotesIntoTheirFolders() {
        let groups = NoteGroups.make(from: [
            found("/Users/you/Documents/Uni/Semester 3/Deadline.dearme", created: 2),
            found("/Users/you/Downloads/Tax.dearme"),
            found("/Users/you/Desktop/Wi-Fi.dearme"),
            found("/Users/you/Dear Me Support/Loose/Note.dearme"),
            found("/Users/you/Documents/Uni/Semester 3/Ask Lena.dearme", created: 1),
        ], places: places)
        #expect(groups.map(\.name) == ["Loose", "Desktop", "Downloads", "Semester 3"])
        #expect(groups.map(\.kind) == [.loose, .desktop, .folder, .folder])
        #expect(groups[3].hint == "Documents › Uni")
        #expect(groups[3].notes.map(\.title) == ["Ask Lena", "Deadline"])
        #expect(NoteGroups.summary(of: groups) == "5 notes in 4 places")
    }

    @Test func tellsWhereAFolderIs() {
        let home = URL(fileURLWithPath: "/Users/you")
        #expect(NoteGroups.hint(for: URL(fileURLWithPath: "/Users/you/Downloads"), home: home) == "")
        #expect(NoteGroups.hint(for: URL(fileURLWithPath: "/Users/you/Documents/Work/Invoices"), home: home) == "Documents › Work")
        #expect(NoteGroups.hint(for: URL(fileURLWithPath: "/Volumes/Stick/Photos"), home: home) == "Volumes › Stick")
    }

    @Test func searchLooksAtTitleAndText() {
        let note = found("/Users/you/Desktop/Café list.dearme", "Ask Lena for the stats slides")
        #expect(NoteGroups.matches(note, query: ""))
        #expect(NoteGroups.matches(note, query: "lena"))
        #expect(NoteGroups.matches(note, query: "slides LENA"))
        #expect(NoteGroups.matches(note, query: "cafe"))
        #expect(!NoteGroups.matches(note, query: "lena invoice"))
    }

    @Test func searchDropsEmptyGroups() {
        let groups = NoteGroups.make(from: [
            found("/Users/you/Desktop/A.dearme", "milk"), found("/Users/you/Downloads/B.dearme", "bread"),
        ], places: places)
        let hits = NoteGroups.filter(groups, query: "bread")
        #expect(hits.map(\.name) == ["Downloads"])
        #expect(NoteGroups.filter(groups, query: "  ").count == 2)
        #expect(NoteGroups.summary(of: []) == "No notes yet")
        #expect(NoteGroups.summary(of: hits) == "1 note in 1 place")
    }
}
