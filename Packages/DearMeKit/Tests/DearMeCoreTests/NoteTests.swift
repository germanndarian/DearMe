import Foundation
import Testing
@testable import DearMeCore

struct NoteTests {
    @Test func survivesARoundTrip() throws {
        var note = Note(text: "Hand in by Fri 15 Jan!", colour: .pink, paper: .lined, writing: .hand, tilt: 1.5,
                        now: Date(timeIntervalSince1970: 1_800_000_000))
        note.modified = Date(timeIntervalSince1970: 1_800_000_600)
        let back = try Note.decoded(from: note.encoded())
        #expect(back == note)
    }

    @Test func opensANoteWithMissingFields() throws {
        let note = try Note.decoded(from: Data(#"{"text":"only text"}"#.utf8))
        #expect(note.text == "only text")
        #expect(note.colour == .yellow)
        #expect(note.paper == .plain)
        #expect(note.writing == .marker)
        #expect(note.tilt == 0)
        #expect(note.modified == note.created)
    }

    @Test func opensANoteFromANewerVersion() throws {
        let json = #"{"version":9,"text":"hi","colour":"teal","paper":"graph","writing":"comic","sticker":"star"}"#
        let note = try Note.decoded(from: Data(json.utf8))
        #expect(note.version == 9)
        #expect(note.text == "hi")
        #expect(note.colour == .yellow)
        #expect(note.paper == .plain)
        #expect(note.writing == .marker)
    }

    @Test func refusesWhatIsNotANote() {
        #expect(throws: (any Error).self) { try Note.decoded(from: Data("not json".utf8)) }
        #expect(throws: (any Error).self) { try Note.decoded(from: Data("[1,2,3]".utf8)) }
    }

    @Test func keepsAColourOfYourOwn() throws {
        let note = Note(text: "teal", colour: .blue, custom: 0x20b2aa, tilt: 0)
        let back = try Note.decoded(from: note.encoded())
        #expect(back.custom == 0x20b2aa)
        #expect(back.tint.paper == 0x20b2aa)
        #expect(String(decoding: try note.encoded(), as: UTF8.self).contains("#20b2aa"))
        // Without one, nothing about it is written, and the named colour counts.
        let plain = Note(colour: .pink)
        #expect(!String(decoding: try plain.encoded(), as: UTF8.self).contains("custom"))
        #expect(plain.tint == NoteColour.pink.tint)
    }

    @Test func inkStaysReadableOnAnyPaper() {
        for paper: UInt32 in [0xffffff, 0xffe872, 0x20b2aa, 0x888888, 0x1c1c1e, 0x000000, 0x7a1fa2] {
            let tint = NoteTint.derived(from: paper)
            let contrast = abs(NoteTint.luminance(tint.ink) - NoteTint.luminance(paper))
            #expect(contrast > 0.35, "ink on \(NoteTint.string(paper))")
            #expect(tint.fold != paper)
        }
        #expect(NoteTint.parse("#FFcc00") == 0xffcc00)
        #expect(NoteTint.parse("ffcc00") == 0xffcc00)
        #expect(NoteTint.parse("red") == nil)
        #expect(NoteTint.string(0x00ff0a) == "#00ff0a")
    }

    @Test func aNewNoteIsOnlySlightlyTilted() {
        for _ in 0..<50 {
            #expect(abs(Note().tilt) <= 2.5)
        }
    }
}
